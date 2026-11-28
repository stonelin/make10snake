#!/usr/bin/env python3
"""
《凑十小蛇》v2.2 Colab 一键脱管批量生成脚本
生成内容：
  Phase 1: FLUX.2 [klein] 4B
    - 6 套全新小蛇皮肤（每套 6 表情蛇头 + 蛇身 + 蛇尾 + 预览卡；head_happy 与预览卡各 2 候选，其余 1 候选 = 66 张）
    - 5 套全新无缝场景背景（每套 2 候选 = 10 张）
  -> /free
  Phase 2: Stable Audio 3.0 Medium Base
    - 6 种柔和、非尖锐的“小蛇咬尾巴”备选音效（sfx_self_bonk_opt1..6）
  -> 打包单文件 tar.gz 上传至 $RCLONE_DRIVE_DEST（规避 Drive 单文件限流）
"""

import glob
import json
import os
import subprocess
import time
import urllib.request

COMFY_DIR = "/content/ComfyUI"
OUT_ROOT = f"{COMFY_DIR}/output"
BATCH_SUB = "make10_snake_v2"
TAR_LOCAL = "/tmp/make10_snake_batch_v2.tar.gz"
DRIVE_DEST = os.environ.get("RCLONE_DRIVE_DEST", "gdrive:make10_snake_batch_v2/")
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

    sh("uv pip install --system -q huggingface_hub hf_transfer || pip install -q huggingface_hub hf_transfer", check=False)
    os.environ["HF_HUB_ENABLE_HF_TRANSFER"] = "1"

    needed_models = [
        ("diffusion_models/flux-2-klein-4b.safetensors", "diffusion_models", ["Comfy-Org/flux2-klein-4B", "Comfy-Org/Flux-2-Klein-4B", "black-forest-labs/FLUX.2-klein-4B"]),
        ("text_encoders/qwen_3_4b_fp4_flux2.safetensors", "text_encoders", ["Comfy-Org/flux2-klein-4B", "Comfy-Org/Flux-2-Klein-4B", "Comfy-Org/flux2-dev"]),
        ("vae/flux2-vae.safetensors", "vae", ["Comfy-Org/flux2-dev", "Comfy-Org/flux2-klein-4B"]),
        ("checkpoints/stable_audio_3_medium_base.safetensors", "checkpoints", ["Comfy-Org/stable-audio-3"]),
        ("text_encoders/t5gemma_b_b_ul2.safetensors", "text_encoders", ["Comfy-Org/stable-audio-3"]),
    ]
    for rel_path, sub_dir, repos in needed_models:
        dst_dir = f"{COMFY_DIR}/models/{sub_dir}"
        dst_file = f"{COMFY_DIR}/models/{rel_path}"
        fname = os.path.basename(rel_path)
        if not os.path.exists(dst_file):
            download_from_hf(fname, dst_dir, repos)
        print(f"[MODEL] {fname} exists={os.path.exists(dst_file)}", flush=True)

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
    return len(glob.glob(f"{OUT_ROOT}/{prefix}_*.*")) > 0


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


def run_stable_audio_3(prompt_text: str, duration: int, seed: int, prefix: str) -> None:
    if already_generated(prefix):
        print(f"[Skip] {prefix}", flush=True)
        return
    full_prompt = f"{prompt_text}. Length: {duration} seconds"
    wf = {
        "25": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "stable_audio_3_medium_base.safetensors"}},
        "26": {"class_type": "CLIPLoader", "inputs": {"clip_name": "t5gemma_b_b_ul2.safetensors", "type": "stable_audio", "device": "default"}},
        "6": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["26", 0], "text": full_prompt}},
        "7": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["26", 0], "text": "high pitched squeak, mouse squeak, screech, shrill whistle, harsh noise"}},
        "11": {"class_type": "EmptyLatentAudio", "inputs": {"seconds": float(duration), "batch_size": 1}},
        "3": {"class_type": "KSampler", "inputs": {"model": ["25", 0], "positive": ["6", 0], "negative": ["7", 0], "latent_image": ["11", 0], "seed": seed, "steps": 50, "cfg": 7.0, "sampler_name": "lcm", "scheduler": "simple", "denoise": 1.0}},
        "12": {"class_type": "VAEDecodeAudio", "inputs": {"samples": ["3", 0], "vae": ["25", 2]}},
        "57": {"class_type": "SaveAudio", "inputs": {"audio": ["12", 0], "filename_prefix": prefix}},
    }
    submit_and_wait(wf, "57", "audio")


def run_phase1_flux() -> None:
    print("\n================ PHASE 1: FLUX.2 [klein] 4B (6 skins + 5 backgrounds) ================", flush=True)
    new_skins = [
        ("ocean_whale", "cute chubby pastel ocean-blue baby whale candy snake with tiny water droplet spout and sky-blue belly"),
        ("bamboo_panda", "cute chubby cream-white and soft charcoal baby panda candy snake with round black ears and tiny green bamboo leaf"),
        ("ice_penguin", "cute plump frosty ice-blue and creamy-white baby penguin candy snake with tiny orange beak and cozy knit scarf"),
        ("sunny_lion", "cute plump golden-yellow baby lion cub candy snake with fluffy warm-orange candy mane"),
        ("cloud_unicorn", "cute dreamy pastel pink-and-lavender baby unicorn candy snake with tiny golden spiral horn and fluffy white cloud tuft"),
        ("pumpkin_elf", "cute plump warm-orange glossy pumpkin candy snake with curly green vine leaf stem"),
    ]
    exprs = [
        ("head_happy", "side-profile head strictly facing right, big sparkling cute eyes, rosy cheeks, cheerful happy smile", 2),
        ("head_open", "side-profile head strictly facing right, excited wide eyes, cute open mouth ready to chomp fruit", 1),
        ("head_joy", "side-profile head strictly facing right, happy crescent closed smiling eyes, big rosy joyful grin", 1),
        ("head_full", "side-profile head strictly facing right, super chubby puffed-out cheeks stuffed full of food, funny satisfied burping face", 1),
        ("head_hungry", "side-profile head strictly facing right, watery puppy eyes, cute pouty hungry frown", 1),
        ("head_dizzy", "side-profile head strictly facing right, cute cartoon spiral dizzy eyes, tiny tongue sticking out", 1),
    ]

    for idx_s, (sid, sdesc) in enumerate(new_skins):
        for idx_e, (ename, edesc, copies) in enumerate(exprs):
            for v in range(1, copies + 1):
                p = f"{STYLE}, {sdesc} {edesc}, {ISO}"
                run_flux2_klein(p, 768, 768, 21000 + idx_s * 1000 + idx_e * 50 + v * 7, f"{BATCH_SUB}/skins/{sid}/{ename}_v{v}")
        for idx_p, (part, pdesc, w, h, copies) in enumerate([
            ("body_segment", f"single round glossy sphere body segment matching {sdesc}, clean circular orb", 768, 768, 1),
            ("tail_tip", f"cute tapered round tail tip pointing right matching {sdesc}", 768, 768, 1),
            ("skin_card_preview", f"full-body adorable coiled pose portrait of {sdesc}, smiling happily", 896, 672, 2),
        ]):
            for v in range(1, copies + 1):
                p = f"{STYLE}, {pdesc}, {ISO}"
                run_flux2_klein(p, w, h, 28000 + idx_s * 1000 + idx_p * 50 + v * 11, f"{BATCH_SUB}/skins/{sid}/{part}_v{v}")

    # 5 套全新无缝场景背景（每套 2 候选供挑选）
    new_bgs = [
        ("bg_beach_tile", "seamless top-down sunny pastel golden sand beach and gentle shallow turquoise water foam game background, tiny subtle seashells and starfish pattern, soft low-contrast relaxing surface, no text, no characters"),
        ("bg_starry_tile", "seamless top-down cozy dreamy indigo twilight sky game background with soft pastel nebula clouds and tiny faint golden stars and crescent moons, smooth low-contrast eye-friendly surface so bright fruits pop clearly, no text"),
        ("bg_candy_tile", "seamless top-down pastel cream-pink and vanilla macaron candy land meadow game background, very subtle faint sugar sprinkles and soft gingham tiles, gentle low-contrast relaxing surface, no text"),
        ("bg_sakura_tile", "seamless top-down spring pastel mint-cream lawn game background scattered with very subtle faint soft pink cherry blossom petals, gentle low-contrast relaxing surface, no text"),
        ("bg_snow_tile", "seamless top-down cozy pastel ice-blue and snowy white winter wonderland game background with very subtle faint crystal snowflakes and soft frosty sparkles, gentle low-contrast relaxing surface, no text"),
    ]
    for idx_b, (bname, bdesc) in enumerate(new_bgs):
        for v in range(1, 3):
            run_flux2_klein(bdesc, 1024, 1024, 35000 + idx_b * 100 + v * 13, f"{BATCH_SUB}/bg/{bname}_v{v}")


def run_phase2_audio() -> None:
    print("\n================ PHASE 2: Stable Audio 3.0 Medium Base (6 bonk SFX options) ================", flush=True)
    bonk_options = [
        ("sfx_self_bonk_opt1", "Warm hollow wooden cork pop and soft muted thump sound effect, cozy cartoon casual game, low-mid frequency, pleasant and cute, no squeak"),
        ("sfx_self_bonk_opt2", "Soft plump jelly cushion wobble bounce boing sound effect, gentle warm rubbery low-mid tone, cute kids puzzle game, smooth and friendly"),
        ("sfx_self_bonk_opt3", "Gentle muted hand drum bongo soft double tap thump sound effect, warm wooden acoustic percussion, playful kids game"),
        ("sfx_self_bonk_opt4", "Soft rounded warm wooden marimba low note gentle knock bonk sound effect, cozy playful cartoon bump, pleasant acoustic tone"),
        ("sfx_self_bonk_opt5", "Soft muffled plush pillow puff bump thud with gentle wooden tap sound effect, cozy lighthearted cartoon game, warm low tone"),
        ("sfx_self_bonk_opt6", "Soft gentle low-pitched bubble bloop and warm hollow woodblock knock sound effect, cute candy casual game, smooth and pleasant"),
    ]
    for idx, (name, desc) in enumerate(bonk_options):
        run_stable_audio_3(desc, 2, 41000 + idx * 97, f"{BATCH_SUB}/audio/sfx/{name}")


def package_and_upload() -> None:
    print("\n================ PACKAGING & UPLOADING TO GOOGLE DRIVE ================", flush=True)
    sh(f"tar -czf {TAR_LOCAL} -C {OUT_ROOT} {BATCH_SUB}")
    sh(f"ls -lh {TAR_LOCAL}")
    sh(f"rclone --config {RCLONE_CONF} copy {TAR_LOCAL} {DRIVE_DEST} --stats 10s --stats-one-line -v")
    sh(f"rclone --config {RCLONE_CONF} ls {DRIVE_DEST}make10_snake_batch_v2.tar.gz")
    print("[ALL DONE] Safe to stop Colab VM now!", flush=True)


if __name__ == "__main__":
    t_start = time.perf_counter()
    ensure_environment()
    run_phase1_flux()
    free_vram()
    run_phase2_audio()
    free_vram()
    package_and_upload()
    print(f"[TOTAL ELAPSED] {(time.perf_counter() - t_start) / 60.0:.2f} minutes", flush=True)
