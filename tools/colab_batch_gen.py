#!/usr/bin/env python3
"""
《凑十小蛇》Colab L4 一键脱管批量生成脚本（242 张候选图 + 48 条无损音频 = 290 项）
严格遵循 comfyui-colab-gen 规范：
  Phase 1: FLUX.2 [klein] 4B (211 images: 6 skins + 9 fruits + 9 cards + bg/UI/vfx)
  -> /free
  Phase 2: MOSS-Image INT8 (31 images: art numbers 0..10, + = ?, Chinese title logo)
  -> /free
  Phase 3: Stable Audio 3.0 Medium Base (48 audio: 4 BGM/jingles + 12 cartoon SFX x3)
  -> rclone upload to $RCLONE_DRIVE_DEST
支持断点续跑（已存在输出文件自动跳过）。
"""

import glob
import json
import os
import subprocess
import time
import urllib.request

COMFY_DIR = "/content/ComfyUI"
OUT_ROOT = f"{COMFY_DIR}/output"
BATCH_SUB = "make10_snake_v1"
DRIVE_DEST = os.environ.get("RCLONE_DRIVE_DEST", "gdrive:make10_snake_batch_v1")
RCLONE_CONF = "/tmp/rclone.conf"
BASE = "http://127.0.0.1:8188"

STYLE = (
    "Cut the Rope and Candy Crush style, glossy 2D hand-painted casual mobile game art, "
    "plump cute gummy candy texture, soft warm colored outline, no harsh black lines, "
    "top-left 45-degree soft specular highlight, vibrant pastel macaron colors, "
    "ultra-clean polished game asset, centered composition with generous padding"
)
ISO = (
    "isolated single game sprite on solid pure flat white background #FFFFFF, "
    "no ground shadow, no text, no letters, no numbers, no watermark, crisp silhouette"
)


def sh(cmd: str, check: bool = True) -> None:
    print(f"[CMD] {cmd}", flush=True)
    subprocess.run(cmd, shell=True, check=check)


def is_comfy_ready() -> bool:
    try:
        return urllib.request.urlopen(f"{BASE}/system_stats", timeout=3).status == 200
    except Exception:
        return False


def download_from_hf(fname: str, dst_dir: str, candidate_repos: list) -> bool:
    from huggingface_hub import HfApi, hf_hub_download
    api = HfApi()
    os.makedirs(dst_dir, exist_ok=True)
    dst_file = os.path.join(dst_dir, fname)
    if os.path.exists(dst_file):
        return True
    for repo in candidate_repos:
        try:
            files = api.list_repo_files(repo)
            match = next((f for f in files if os.path.basename(f) == fname), None)
            if match:
                print(f"[HF] Downloading {repo}/{match} -> {dst_file}", flush=True)
                local_path = hf_hub_download(repo_id=repo, filename=match, local_dir="/tmp/hf_dl")
                sh(f"mv -f '{local_path}' '{dst_file}'")
                return True
        except Exception as e:
            print(f"[HF] Skip {repo}: {e}", flush=True)
    # Fallback: search Comfy-Org repos
    try:
        for m in api.list_models(author="Comfy-Org", limit=60):
            try:
                files = api.list_repo_files(m.id)
                match = next((f for f in files if os.path.basename(f) == fname), None)
                if match:
                    print(f"[HF-SEARCH] Found {m.id}/{match} -> {dst_file}", flush=True)
                    local_path = hf_hub_download(repo_id=m.id, filename=match, local_dir="/tmp/hf_dl")
                    sh(f"mv -f '{local_path}' '{dst_file}'")
                    return True
            except Exception:
                pass
    except Exception as e:
        print(f"[HF-SEARCH] Error: {e}", flush=True)
    return False


def ensure_environment() -> None:
    if os.path.exists("/content/rclone-oauth.conf") and not os.path.exists(RCLONE_CONF):
        sh(f"cp /content/rclone-oauth.conf {RCLONE_CONF}")
    if subprocess.run("which rclone", shell=True).returncode != 0:
        sh("curl -fsSL https://rclone.org/install.sh | bash")

    if not os.path.exists(COMFY_DIR):
        sh(f"git clone --depth 1 https://github.com/comfyanonymous/ComfyUI.git {COMFY_DIR}")
        sh(f"cd {COMFY_DIR} && (uv pip install --system -r requirements.txt || pip install -q -r requirements.txt)")

    # 确保 huggingface_hub 可用并开启 hf_transfer 极速下载
    sh("uv pip install --system -q huggingface_hub hf_transfer || pip install -q huggingface_hub hf_transfer", check=False)
    os.environ["HF_HUB_ENABLE_HF_TRANSFER"] = "1"

    needed_models = [
        ("diffusion_models/flux-2-klein-4b.safetensors", "diffusion_models", ["Comfy-Org/flux2-klein-4B", "Comfy-Org/Flux-2-Klein-4B", "black-forest-labs/FLUX.2-klein-4B"]),
        ("text_encoders/qwen_3_4b_fp4_flux2.safetensors", "text_encoders", ["Comfy-Org/flux2-klein-4B", "Comfy-Org/Flux-2-Klein-4B", "Comfy-Org/flux2-dev"]),
        ("vae/flux2-vae.safetensors", "vae", ["Comfy-Org/flux2-dev", "Comfy-Org/flux2-klein-4B", "Comfy-Org/MOSS-Image"]),
        ("diffusion_models/moss_image_sft_int8_convrot.safetensors", "diffusion_models", ["Comfy-Org/MOSS-Image"]),
        ("text_encoders/qwen3.5_9b_int8_convrot.safetensors", "text_encoders", ["Comfy-Org/MOSS-Image"]),
        ("vae/flux2-vae_small.safetensors", "vae", ["Comfy-Org/MOSS-Image", "Comfy-Org/flux2-dev"]),
        ("checkpoints/stable_audio_3_medium_base.safetensors", "checkpoints", ["Comfy-Org/stable-audio-3"]),
        ("text_encoders/t5gemma_b_b_ul2.safetensors", "text_encoders", ["Comfy-Org/stable-audio-3"]),
    ]
    for rel_path, sub_dir, repos in needed_models:
        dst_dir = f"{COMFY_DIR}/models/{sub_dir}"
        dst_file = f"{COMFY_DIR}/models/{rel_path}"
        fname = os.path.basename(rel_path)
        if not os.path.exists(dst_file):
            download_from_hf(fname, dst_dir, repos)
        # 若 flux2-vae_small.safetensors 找不到但 flux2-vae.safetensors 存在，软链接复用
        if fname == "flux2-vae_small.safetensors" and not os.path.exists(dst_file):
            alt_vae = f"{COMFY_DIR}/models/vae/flux2-vae.safetensors"
            if os.path.exists(alt_vae):
                sh(f"ln -sf '{alt_vae}' '{dst_file}'")
        print(f"[MODEL] {fname} exists={os.path.exists(dst_file)}", flush=True)

    # 重启或确保 ComfyUI 识别新下载的模型
    if is_comfy_ready():
        try:
            free_vram()
        except Exception:
            pass
    else:
        log_f = open("/tmp/comfyui.log", "wb")
        subprocess.Popen(
            ["python3", "main.py", "--listen", "127.0.0.1", "--port", "8188"],
            cwd=COMFY_DIR,
            stdout=log_f,
            stderr=subprocess.STDOUT,
        )
        for _ in range(90):
            if is_comfy_ready():
                print("[ComfyUI] Ready at http://127.0.0.1:8188", flush=True)
                break
            time.sleep(2)
        else:
            raise RuntimeError("ComfyUI failed to start; inspect /tmp/comfyui.log")


def free_vram() -> None:
    req = urllib.request.Request(
        f"{BASE}/free",
        data=json.dumps({"unload_models": True, "free_memory": True}).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    urllib.request.urlopen(req, timeout=30).read()
    time.sleep(2)


def already_generated(prefix: str) -> bool:
    matches = glob.glob(f"{OUT_ROOT}/{prefix}_*.*")
    return len(matches) > 0


def submit_and_wait(workflow: dict, output_node: str, media_key: str = "images") -> str:
    req = urllib.request.Request(
        f"{BASE}/prompt",
        data=json.dumps({"prompt": workflow}).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    prompt_id = json.loads(urllib.request.urlopen(req, timeout=30).read().decode("utf-8"))["prompt_id"]
    t0 = time.perf_counter()
    last_hb = t0
    while True:
        hist = json.loads(urllib.request.urlopen(f"{BASE}/history/{prompt_id}", timeout=30).read().decode("utf-8"))
        if prompt_id in hist:
            entry = hist[prompt_id]
            if entry["status"]["status_str"] != "success":
                raise RuntimeError(entry["status"].get("messages"))
            info = entry["outputs"][output_node][media_key][0]
            rel = f"{info.get('subfolder', '')}/{info['filename']}".lstrip("/")
            print(f"[Done] {rel} ({time.perf_counter() - t0:.1f}s)", flush=True)
            return f"{OUT_ROOT}/{rel}"
        now = time.perf_counter()
        if now - last_hb >= 15.0:
            print(f"  [Waiting] {prompt_id[:8]} elapsed={now - t0:.0f}s", flush=True)
            last_hb = now
        time.sleep(1.5)


def run_flux2_klein(prompt_text: str, width: int, height: int, seed: int, prefix: str) -> None:
    if already_generated(prefix):
        print(f"[Skip] {prefix}", flush=True)
        return
    wf = {
        "70": {"class_type": "UNETLoader", "inputs": {"unet_name": "flux-2-klein-4b.safetensors", "weight_dtype": "default"}},
        "71": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp4_flux2.safetensors", "type": "flux2", "device": "default"}},
        "72": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "74": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt_text, "clip": ["71", 0]}},
        "76": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["74", 0]}},
        "66": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "61": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "62": {"class_type": "Flux2Scheduler", "inputs": {"steps": 4, "width": width, "height": height}},
        "63": {"class_type": "CFGGuider", "inputs": {"cfg": 1.0, "model": ["70", 0], "positive": ["74", 0], "negative": ["76", 0]}},
        "73": {"class_type": "RandomNoise", "inputs": {"noise_seed": seed}},
        "64": {"class_type": "SamplerCustomAdvanced", "inputs": {"noise": ["73", 0], "guider": ["63", 0], "sampler": ["61", 0], "sigmas": ["62", 0], "latent_image": ["66", 0]}},
        "65": {"class_type": "VAEDecode", "inputs": {"samples": ["64", 0], "vae": ["72", 0]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["65", 0]}},
    }
    submit_and_wait(wf, "9", "images")


def run_moss_image(prompt_text: str, width: int, height: int, seed: int, prefix: str) -> None:
    if already_generated(prefix):
        print(f"[Skip] {prefix}", flush=True)
        return
    wf = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "moss_image_sft_int8_convrot.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen3.5_9b_int8_convrot.safetensors", "type": "moss_image", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae_small.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt_text, "clip": ["2", 0]}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": "nsfw, worst quality, blurry, messy background, extra text, watermark", "clip": ["2", 0]}},
        "6": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "7": {"class_type": "KSampler", "inputs": {"seed": seed, "steps": 16, "cfg": 2.5, "sampler_name": "er_sde", "scheduler": "simple", "denoise": 1.0, "model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "latent_image": ["6", 0]}},
        "8": {"class_type": "VAEDecode", "inputs": {"samples": ["7", 0], "vae": ["3", 0]}},
        "9": {"class_type": "SaveImage", "inputs": {"filename_prefix": prefix, "images": ["8", 0]}},
    }
    submit_and_wait(wf, "9", "images")


def run_stable_audio_3(prompt_text: str, duration: int, seed: int, prefix: str) -> None:
    if already_generated(prefix):
        print(f"[Skip] {prefix}", flush=True)
        return
    full_prompt = f"{prompt_text}. Length: {duration} seconds"
    wf = {
        "25": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "stable_audio_3_medium_base.safetensors"}},
        "26": {"class_type": "CLIPLoader", "inputs": {"clip_name": "t5gemma_b_b_ul2.safetensors", "type": "stable_audio", "device": "default"}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["26", 0], "text": full_prompt}},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["26", 0], "text": ""}},
        "11": {"class_type": "EmptyLatentAudio", "inputs": {"seconds": float(duration), "batch_size": 1}},
        "3": {"class_type": "KSampler", "inputs": {"model": ["25", 0], "positive": ["6", 0], "negative": ["7", 0], "latent_image": ["11", 0], "seed": seed, "steps": 50, "cfg": 7.0, "sampler_name": "lcm", "scheduler": "simple", "denoise": 1.0}},
        "12": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["3", 0], "vae": ["25", 2]}},
        "57": {"class_type": "SaveAudio", "inputs": {"audio": ["12", 0], "filename_prefix": prefix}},
    }
    submit_and_wait(wf, "57", "audio")


def run_phase1_flux() -> None:
    print("\n================ PHASE 1: FLUX.2 [klein] 4B (211 images) ================", flush=True)
    skins = [
        ("candy_snake", "cute plump mint-green gummy candy snake", 3),
        ("strawberry_snake", "cute plump pink strawberry candy snake with tiny yellow seeds and green leafy crown", 2),
        ("dino_bobo", "cute chubby lime-green baby dinosaur with tiny round yellow back spikes", 2),
        ("rainbow_gummy", "cute dreamy pastel pink-and-lavender rainbow gummy candy snake with tiny star sparkles", 2),
        ("honey_bee", "cute chubby bright yellow honey bee creature with warm brown stripes, tiny antennae and translucent wings", 2),
        ("star_dragon", "cute chibi starry indigo-violet cosmic baby dragon with tiny round golden horns and glowing star dust", 2),
    ]
    exprs = [
        ("head_happy", "side-profile head strictly facing right, big sparkling cute eyes, rosy cheeks, cheerful happy smile"),
        ("head_open", "side-profile head strictly facing right, excited wide eyes, cute open mouth ready to chomp fruit"),
        ("head_joy", "side-profile head strictly facing right, happy crescent closed smiling eyes, big rosy joyful grin"),
        ("head_full", "side-profile head strictly facing right, super chubby puffed-out cheeks stuffed full of food, funny satisfied burping face"),
        ("head_hungry", "side-profile head strictly facing right, watery puppy eyes, cute pouty hungry frown"),
        ("head_dizzy", "side-profile head strictly facing right, cute cartoon spiral dizzy eyes, tiny tongue sticking out"),
    ]

    for sid, sdesc, copies in skins:
        for ename, edesc in exprs:
            for v in range(1, copies + 1):
                p = f"{STYLE}, {sdesc} {edesc}, {ISO}"
                run_flux2_klein(p, 768, 768, 1000 + hash((sid, ename, v)) % 900000, f"{BATCH_SUB}/skins/{sid}/{ename}_v{v}")
        for part, pdesc, w, h in [
            ("body_segment", f"single round glossy sphere body segment matching {sdesc}, clean circular orb", 768, 768),
            ("tail_tip", f"cute tapered round tail tip pointing right matching {sdesc}", 768, 768),
            ("skin_card_preview", f"full-body adorable coiled pose portrait of {sdesc}, smiling happily", 896, 672),
        ]:
            for v in range(1, copies + 1):
                p = f"{STYLE}, {pdesc}, {ISO}"
                run_flux2_klein(p, w, h, 2000 + hash((sid, part, v)) % 900000, f"{BATCH_SUB}/skins/{sid}/{part}_v{v}")

    # 共享头顶数字气泡与金色奖牌底托
    for name, desc in [
        ("head_number_bubble", "cute glossy cream-white round speech bubble badge with tiny pointer at bottom and pastel sky-blue icing border, completely blank center"),
        ("badge_ten_base", "shiny round golden candy medal coin emblem with glossy rim, completely smooth blank center"),
    ]:
        for v in range(1, 4):
            run_flux2_klein(f"{STYLE}, {desc}, {ISO}", 768, 768, 3000 + v * 17, f"{BATCH_SUB}/skins/candy_snake/{name}_v{v}")

    # 9 种水果局内图标 (x3) + 9 张拟人水果宝宝图鉴卡 (x2)
    fruits = [
        (1, "plump glossy red cherry with cute green stem"),
        (2, "plump juicy red strawberry with tiny yellow seeds and fresh green leaves"),
        (3, "plump round bright yellow lemon with a fresh green leaf"),
        (4, "crisp glossy round green apple with tiny brown stem and leaf"),
        (5, "plump glossy sapphire-blue blueberry with tiny star crown"),
        (6, "compact round bunch of glossy purple grapes with tiny green leaf"),
        (7, "plump soft pink-and-cream juicy peach with tiny green leaf"),
        (8, "plump round mini green striped watermelon"),
        (9, "plump round golden-yellow mini pineapple with cute spiky green crown"),
    ]
    for fid, fdesc in fruits:
        for v in range(1, 4):
            run_flux2_klein(f"{STYLE}, single adorable game fruit icon of {fdesc}, centered circular silhouette, {ISO}", 768, 768, 4000 + fid * 31 + v, f"{BATCH_SUB}/fruits/fruit_{fid}_v{v}")
        for v in range(1, 3):
            run_flux2_klein(f"{STYLE}, adorable kawaii chibi character illustration of a smiling baby {fdesc} with big sparkling eyes and tiny waving hands, dreamy soft pastel candy card background, no text, no watermark", 768, 960, 4500 + fid * 37 + v, f"{BATCH_SUB}/fruits/card_fruit_{fid}_v{v}")

    # 场景、十格阵、摇杆、UI、特效
    misc_items = [
        ("bg/bg_orchard_tile", "seamless top-down sunny pastel cream-green meadow grass game background with very subtle faint tiny clover and daisy pattern, soft low-contrast relaxing surface, no text", 1024, 1024, 3),
        ("bg/bg_menu_hero", "fairy-tale sunny orchard landscape game menu background, bright pastel blue sky with fluffy white clouds, soft pastel rainbow arch, rolling green hills with distant cute fruit trees, open clean space in center, no text, no characters", 1280, 720, 3),
        ("ui/tenframe_basket", f"{STYLE}, top-down cute rounded woven wooden picnic basket tray neatly divided into 2 rows by 5 columns of 10 cozy round slots, {ISO}", 1024, 448, 3),
        ("ui/joystick_base", f"{STYLE}, round translucent frosted cream-white circular touch joystick base ring with four tiny pastel blue directional dots, {ISO}", 768, 768, 2),
        ("ui/joystick_knob", f"{STYLE}, plump glossy mint-green round candy orb joystick thumbstick button with creamy highlight, {ISO}", 768, 768, 2),
        ("ui/star_filled", f"{STYLE}, chunky glossy golden five-pointed reward star icon with bright shine, {ISO}", 768, 768, 2),
        ("ui/star_empty", f"{STYLE}, chunky recessed soft pastel-gray empty five-pointed star slot icon, {ISO}", 768, 768, 2),
        ("ui/flower_bud", f"{STYLE}, cute tiny pastel green unopened flower bud badge icon, {ISO}", 768, 768, 2),
        ("ui/flower_green", f"{STYLE}, cute smiling blooming emerald-green daisy flower badge icon, {ISO}", 768, 768, 2),
        ("ui/flower_yellow", f"{STYLE}, cute blooming sunny-yellow daisy flower badge icon, {ISO}", 768, 768, 2),
        ("ui/flower_red", f"{STYLE}, cute blooming coral-red daisy flower badge icon, {ISO}", 768, 768, 2),
        ("ui/badge_weakness_clear", f"{STYLE}, shiny golden round victory medal with colorful rainbow ribbon badge, {ISO}", 768, 768, 2),
        ("ui/ico_tutorial_hand", f"{STYLE}, cute plump white cartoon gloved pointing hand icon for kid tutorial, {ISO}", 768, 768, 2),
        ("ui/ico_trophy", f"{STYLE}, cute chunky golden cartoon trophy cup icon with star emblem, {ISO}", 768, 768, 2),
        ("ui/ico_wall_bounce", f"{STYLE}, cute green bouncy spring shield icon representing soft wall bounce, {ISO}", 768, 768, 2),
        ("ui/ico_wall_deadly", f"{STYLE}, cute cartoon red-and-white striped warning barrier with tiny rounded thorns icon, {ISO}", 768, 768, 2),
        ("vfx/vfx_burp_bubble", f"{STYLE}, glossy translucent iridescent rainbow soap bubble with cute swirling air puff inside, {ISO}", 768, 768, 2),
        ("vfx/vfx_hungry_wave", f"{STYLE}, cute cartoon warm-yellow curved wavy rumble vibration lines effect icon, {ISO}", 768, 768, 2),
        ("vfx/vfx_bonk_star", f"{STYLE}, cute cartoon comic bonk impact burst with tiny golden stars and soft pink puff, {ISO}", 768, 768, 2),
        ("vfx/vfx_cloud_shield", f"{STYLE}, soft glowing fluffy white magical cloud halo ring shield icon, {ISO}", 768, 768, 2),
    ]
    for path_key, desc, w, h, copies in misc_items:
        for v in range(1, copies + 1):
            run_flux2_klein(desc, w, h, 5000 + hash((path_key, v)) % 900000, f"{BATCH_SUB}/{path_key}_v{v}")


def run_phase2_moss() -> None:
    print("\n================ PHASE 2: MOSS-Image INT8 (31 images) ================", flush=True)
    num_style = (
        "Cut the Rope casual game glossy 2D hand-painted typography, chunky plump rounded candy font, "
        "creamy white inner fill with thick warm dark-chocolate brown outline and soft drop shadow, "
        "isolated centered single symbol on pure flat white background #FFFFFF, no extra symbols, no watermark"
    )
    for n in range(10):
        for v in range(1, 3):
            run_moss_image(f"The single bold cute cartoon digit '{n}', {num_style}", 768, 768, 6000 + n * 19 + v, f"{BATCH_SUB}/numbers/num_{n}_v{v}")
    for v in range(1, 3):
        run_moss_image(f"The bold golden candy number '10' with shiny gold gradient fill and thick warm brown outline, sparkling star accents, isolated on pure flat white background #FFFFFF", 768, 768, 6200 + v, f"{BATCH_SUB}/numbers/num_10_v{v}")
    for sname, sym in [("sym_plus", "+"), ("sym_equal", "="), ("sym_question", "?")]:
        for v in range(1, 3):
            run_moss_image(f"The single bold cute cartoon math symbol '{sym}', {num_style}", 768, 768, 6300 + hash((sname, v)) % 10000, f"{BATCH_SUB}/numbers/{sname}_v{v}")

    for v in range(1, 4):
        logo_prompt = (
            "Cute Chinese kids mobile game title logo reading '凑十小蛇' in big chunky glossy 3D candy Chinese lettering, "
            "mint-green, sunny-yellow and strawberry-pink gradient icing with thick warm chocolate outline, "
            "decorated with a tiny cute smiling green snake and colorful mini fruits, "
            "isolated on pure flat white background #FFFFFF, crisp commercial game logo design"
        )
        run_moss_image(logo_prompt, 1024, 512, 6500 + v * 41, f"{BATCH_SUB}/ui/logo_make10_snake_v{v}")


def run_phase3_audio() -> None:
    print("\n================ PHASE 3: Stable Audio 3.0 Medium Base (48 audio) ================", flush=True)
    bgm_list = [
        ("bgm/bgm_menu", 30, "Cheerful sunny fairy-tale orchard kids game menu background music, acoustic ukulele, bright marimba, soft gentle flute, bouncy warm bass, 108 BPM, C major, clean loopable feel"),
        ("bgm/bgm_gameplay", 45, "Playful upbeat kids casual puzzle game background music, crisp wooden xylophone, light pizzicato strings, gentle shaker percussion, warm piano, 118 BPM, F major, joyful and uncluttered"),
        ("bgm/bgm_victory_jingle", 4, "Joyful celebratory cartoon mobile game level clear fanfare jingle, bright marimba and glockenspiel ascending arpeggio with happy chime chord, C major"),
        ("bgm/bgm_retry_jingle", 3, "Cute playful cartoon game try-again jingle, gentle comical descending woodwind and pizzicato notes, warm lighthearted and encouraging"),
    ]
    for path_key, dur, desc in bgm_list:
        for v in range(1, 4):
            run_stable_audio_3(desc, dur, 7000 + hash((path_key, v)) % 900000, f"{BATCH_SUB}/audio/{path_key}_v{v}")

    sfx_list = [
        ("sfx/sfx_eat_correct", 2, "Crisp juicy cartoon fruit bite crunch followed by sparkling bright marimba chime ding, cute mobile game positive feedback sound effect"),
        ("sfx/sfx_eat_too_big", 2, "Cute funny cartoon comical burp hiccup with bouncy inflated balloon bloop, lighthearted children game sound effect"),
        ("sfx/sfx_eat_too_small", 2, "Cute playful cartoon hungry stomach grumble gurgle bubble sound, soft comical children game sound effect"),
        ("sfx/sfx_bean_overflow", 2, "Light bouncy candy jelly beans popping and hopping boing boing sound effect, bright playful"),
        ("sfx/sfx_tail_pop", 2, "Soft gentle soap bubble pop bloop sound effect, cute casual game"),
        ("sfx/sfx_wall_bounce", 2, "Bouncy elastic jelly trampoline boing duang sound effect, cute rubbery cartoon rebound"),
        ("sfx/sfx_self_bonk", 2, "Cute soft cartoon bonk squeaky rubber toy bump sound effect, playful"),
        ("sfx/sfx_cloud_escape", 2, "Soft dreamy magical fluffy cloud whoosh shimmer sound effect"),
        ("sfx/sfx_dizzy", 2, "Classic cute cartoon dizzy spinning stars twinkling xylophone trill sound effect"),
        ("sfx/sfx_ui_click", 1, "Clean glossy wooden candy button pop click UI sound effect"),
        ("sfx/sfx_star_pop", 2, "Sparkling crystal golden star reward ding chime with bright shimmer"),
        ("sfx/sfx_achievement_unlock", 3, "Happy magical harp and glockenspiel four-note achievement unlocked fanfare"),
    ]
    for path_key, dur, desc in sfx_list:
        for v in range(1, 4):
            run_stable_audio_3(desc, dur, 8000 + hash((path_key, v)) % 900000, f"{BATCH_SUB}/audio/{path_key}_v{v}")


def upload_to_drive() -> None:
    print("\n================ UPLOADING TO GOOGLE DRIVE ================", flush=True)
    sh(
        f"rclone --config {RCLONE_CONF} copy {OUT_ROOT}/{BATCH_SUB} {DRIVE_DEST} "
        f"--transfers 4 --stats 10s --stats-one-line -v"
    )
    sh(f"rclone --config {RCLONE_CONF} size {DRIVE_DEST}")
    print("[ALL DONE] Safe to stop Colab VM now!", flush=True)


if __name__ == "__main__":
    t_start = time.perf_counter()
    ensure_environment()
    run_phase1_flux()
    free_vram()
    run_phase2_moss()
    free_vram()
    run_phase3_audio()
    free_vram()
    upload_to_drive()
    print(f"[TOTAL ELAPSED] {(time.perf_counter() - t_start) / 60.0:.2f} minutes", flush=True)
