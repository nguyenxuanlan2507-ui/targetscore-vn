#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Sinh bộ ảnh bia giả lập (TRƯỚC / SAU khi bắn) để kiểm thử thuật toán phát hiện
lỗ đạn của TargetScore VN.

Mỗi "ca kiểm thử" (case) gồm:
    baseline.jpg   ảnh bia TRƯỚC khi bắn (có lỗ cũ, miếng vá, vết rách, bóng khung)
    after.jpg      ảnh bia SAU khi bắn (lỗ mới + đổi ánh sáng + nhiễu + dịch tư thế)
    truth.json     đáp án: toạ độ lỗ đạn mới (mm, gốc tại tâm bia, y hướng lên),
                   4 góc tờ bia trên mỗi ảnh (px), kịch bản, cỡ đạn, số viên...

Kịch bản (scenario):
    easy          chụp gần chính diện, ánh sáng ổn định
    perspective   nghiêng phối cảnh mạnh (yaw/pitch/roll)
    lighting      đổi ánh sáng toàn cục + dốc sáng + bóng mây mờ
    hard_shadow   bóng đổ cứng (cạnh sắc) chỉ xuất hiện ở ảnh SAU
    old_holes     nhiều lỗ cũ + miếng vá + vết rách ở cả hai ảnh
    close_holes   hai lỗ sát nhau (cách ~1.3 lần đường kính) nhưng KHÔNG chồng
    overlap       hai lỗ chồng lên nhau (khoảng cách tâm ~0.5 lần đường kính)
    miss          có một viên trượt khỏi vòng điểm nhưng vẫn nằm trên tờ giấy

Ví dụ:
    python tools/generate_synthetic_targets.py --out tools/synthetic_out --per-scenario 2 --seed 7

Chỉ phụ thuộc numpy và opencv-python. Mọi số liệu đều là giả lập, KHÔNG phải số
đo bia quân sự chính thức.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import cv2
import numpy as np

SCENARIOS = [
    "easy",
    "perspective",
    "lighting",
    "hard_shadow",
    "old_holes",
    "close_holes",
    "overlap",
    "miss",
]

BACKING_BGR = np.array([120, 150, 185], dtype=np.float32)  # tấm lót carton
BOARD_MARGIN_MM = 60.0  # viền gỗ quanh tờ giấy
IMAGE_SIZE = (3000, 2250)  # (rộng, cao) ảnh chụp


# --------------------------------------------------------------------------
# Đọc mẫu bia
# --------------------------------------------------------------------------
def load_template(path: Path) -> dict:
    with open(path, "r", encoding="utf-8") as f:
        t = json.load(f)
    if t.get("type") != "CONCENTRIC":
        raise SystemExit(
            "Script giả lập hiện chỉ vẽ bia CONCENTRIC. Dùng --template trỏ tới "
            "assets/templates/concentric_default.json"
        )
    return t


# --------------------------------------------------------------------------
# Vẽ tờ bia phẳng
# --------------------------------------------------------------------------
class Sheet:
    """Hệ toạ độ mm (x phải, y lên, gốc tại điểm ngắm) <-> pixel canvas."""

    def __init__(self, template: dict, ppm: float):
        self.t = template
        self.ppm = ppm
        self.w_mm = float(template["width_mm"])
        self.h_mm = float(template["height_mm"])
        off = template.get("origin_offset_mm", {"x": 0.0, "y": 0.0})
        self.off_x = float(off["x"])
        self.off_y = float(off["y"])
        self.margin_px = int(round(BOARD_MARGIN_MM * ppm))
        self.sheet_w = int(round(self.w_mm * ppm))
        self.sheet_h = int(round(self.h_mm * ppm))
        self.canvas_w = self.sheet_w + 2 * self.margin_px
        self.canvas_h = self.sheet_h + 2 * self.margin_px

    def mm_to_px(self, x: float, y: float) -> tuple[float, float]:
        cx = self.margin_px + self.sheet_w / 2.0 + self.off_x * self.ppm
        cy = self.margin_px + self.sheet_h / 2.0 - self.off_y * self.ppm
        return cx + x * self.ppm, cy - y * self.ppm

    def sheet_corners_canvas(self) -> np.ndarray:
        m = self.margin_px
        return np.array(
            [
                [m, m],
                [m + self.sheet_w, m],
                [m + self.sheet_w, m + self.sheet_h],
                [m, m + self.sheet_h],
            ],
            dtype=np.float32,
        )


def smooth_noise(shape, sigma, amp, rng):
    n = rng.normal(0, 1, shape).astype(np.float32)
    n = cv2.GaussianBlur(n, (0, 0), sigma)
    n /= max(float(n.std()), 1e-6)
    return n * amp


def put_text(img, text, org, font, scale, color, thickness):
    """cv2.putText chỉ nhận uint8: vẽ lên vùng cắt nhỏ rồi ghép lại vào ảnh float."""
    (tw, th), base = cv2.getTextSize(text, font, scale, thickness)
    pad = 6
    x0 = max(int(org[0]) - pad, 0)
    y0 = max(int(org[1]) - th - pad, 0)
    x1 = min(int(org[0]) + tw + pad, img.shape[1])
    y1 = min(int(org[1]) + base + pad, img.shape[0])
    if x1 <= x0 or y1 <= y0:
        return
    patch = np.clip(img[y0:y1, x0:x1], 0, 255).astype(np.uint8)
    cv2.putText(patch, text, (int(org[0]) - x0, int(org[1]) - y0), font, scale, color, thickness, cv2.LINE_AA)
    img[y0:y1, x0:x1] = patch.astype(np.float32)


def render_base(sheet: Sheet, rng: np.random.Generator) -> np.ndarray:
    """Vẽ bia trống: giấy + vòng + số + gỗ viền. Trả về ảnh BGR float32."""
    H, W = sheet.canvas_h, sheet.canvas_w
    img = np.zeros((H, W, 3), np.float32)

    # Viền gỗ
    wood = np.array([60, 95, 140], np.float32)
    img[:] = wood
    img += smooth_noise((H, W), 40 * sheet.ppm / 8, 10, rng)[..., None]
    streaks = smooth_noise((H, W), 3, 6, rng)
    streaks = cv2.GaussianBlur(streaks, (0, 0), sigmaX=60, sigmaY=1.5)
    img += streaks[..., None] * 2.0

    # Giấy trắng
    m = sheet.margin_px
    paper = np.full((sheet.sheet_h, sheet.sheet_w, 3), 238, np.float32)
    paper += smooth_noise(paper.shape[:2], 1.2, 2.5, rng)[..., None]
    paper += smooth_noise(paper.shape[:2], 25, 3.0, rng)[..., None]
    img[m : m + sheet.sheet_h, m : m + sheet.sheet_w] = paper

    rings = sorted(sheet.t["rings"], key=lambda r: r["score"], reverse=True)
    ppm = sheet.ppm
    ox, oy = sheet.mm_to_px(0, 0)
    center = (int(round(ox)), int(round(oy)))

    # Vòng đen (điểm 10..7) và vòng trắng (6..1)
    black_score_min = 7
    for r in sorted(rings, key=lambda r: r["radius_mm"], reverse=True):
        rad = int(round(r["radius_mm"] * ppm))
        if r["score"] >= black_score_min:
            cv2.circle(img, center, rad, (28, 28, 28), -1, cv2.LINE_AA)
    # Vạch phân vòng
    for r in rings:
        rad = int(round(r["radius_mm"] * ppm))
        color = (225, 225, 225) if r["score"] >= black_score_min else (40, 40, 40)
        cv2.circle(img, center, rad, color, max(2, int(0.5 * ppm)), cv2.LINE_AA)
    inner = sheet.t.get("inner_ten_radius_mm")
    if inner:
        cv2.circle(
            img, center, int(round(inner * ppm)), (225, 225, 225), max(1, int(0.3 * ppm)), cv2.LINE_AA
        )

    # Số vòng (tạo đặc trưng cho căn chỉnh ORB)
    for r in rings:
        if r["score"] >= 10:
            continue
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            tx = center[0] + dx * (int(r["radius_mm"] * ppm) - int(5 * ppm))
            ty = center[1] + dy * (int(r["radius_mm"] * ppm) - int(5 * ppm))
            color = (225, 225, 225) if r["score"] >= black_score_min else (30, 30, 30)
            put_text(
                img,
                str(r["score"]),
                (tx - int(2 * ppm), ty + int(2 * ppm)),
                cv2.FONT_HERSHEY_SIMPLEX,
                0.45 * ppm / 4,
                color,
                max(1, int(0.35 * ppm)),
            )

    # Chữ in ở góc tờ bia (đặc trưng thêm, mô phỏng nhãn in)
    for i, (px, py) in enumerate(
        [(0.08, 0.06), (0.62, 0.06), (0.08, 0.94), (0.62, 0.94)]
    ):
        put_text(
            img,
            ["TARGET", "NO.%03d" % int(rng.integers(100, 999)), "TRAINING", "SHEET"][i],
            (m + int(px * sheet.sheet_w), m + int(py * sheet.sheet_h)),
            cv2.FONT_HERSHEY_DUPLEX,
            0.6 * ppm / 4,
            (60, 60, 60),
            max(1, int(0.4 * ppm)),
        )
    return img


# --------------------------------------------------------------------------
# Lỗ đạn / lỗ cũ / miếng vá
# --------------------------------------------------------------------------
def hole_mask(sheet: Sheet, x_mm, y_mm, diameter_mm, rng, irregular=0.08) -> np.ndarray:
    """Mặt nạ mềm (0..1) của một lỗ đạn không đều."""
    H, W = sheet.canvas_h, sheet.canvas_w
    cx, cy = sheet.mm_to_px(x_mm, y_mm)
    r = diameter_mm / 2.0 * sheet.ppm * rng.uniform(1.0, 1.12)
    n = 18
    ang = np.linspace(0, 2 * np.pi, n, endpoint=False) + rng.uniform(0, 1)
    rad = r * (1 + rng.uniform(-irregular, irregular, n))
    pts = np.stack([cx + rad * np.cos(ang), cy + rad * np.sin(ang)], axis=1)
    mask = np.zeros((H, W), np.float32)
    cv2.fillPoly(mask, [np.round(pts * 16).astype(np.int32)], 1.0, cv2.LINE_AA, shift=4)
    return cv2.GaussianBlur(mask, (0, 0), 0.5 * sheet.ppm / 8 + 0.4)


def apply_hole(img, sheet, x_mm, y_mm, diameter_mm, rng):
    mask = hole_mask(sheet, x_mm, y_mm, diameter_mm, rng)
    # Quầng rách: viền giấy sáng/xơ quanh lỗ
    halo = cv2.GaussianBlur(mask, (0, 0), 0.9 * sheet.ppm / 8 + 0.5) - mask
    halo = np.clip(halo, 0, 1)
    shade = BACKING_BGR + smooth_noise(mask.shape, 1.5, 6, rng)[..., None]
    out = img * (1 - mask[..., None]) + shade * mask[..., None]
    out = out + halo[..., None] * 12.0  # xơ giấy sáng nhẹ quanh mép
    return out


def apply_patch(img, sheet, x_mm, y_mm, rng):
    """Miếng vá giấy dán đè lỗ cũ: đĩa trắng hơi khác tông + viền mỏng."""
    cx, cy = sheet.mm_to_px(x_mm, y_mm)
    rad = int(round(rng.uniform(7.0, 9.5) * sheet.ppm))
    tone = rng.uniform(228, 252)
    cv2.circle(img, (int(cx), int(cy)), rad, (tone, tone, tone - 3), -1, cv2.LINE_AA)
    cv2.circle(img, (int(cx), int(cy)), rad, (170, 170, 170), max(1, int(0.25 * sheet.ppm)), cv2.LINE_AA)
    return img


def random_scratch(img, sheet, rng):
    p1 = (int(rng.uniform(0.1, 0.9) * sheet.canvas_w), int(rng.uniform(0.1, 0.9) * sheet.canvas_h))
    ang = rng.uniform(0, np.pi)
    ln = rng.uniform(15, 60) * sheet.ppm
    p2 = (int(p1[0] + ln * np.cos(ang)), int(p1[1] + ln * np.sin(ang)))
    cv2.line(img, p1, p2, (150, 150, 150), max(1, int(0.2 * sheet.ppm)), cv2.LINE_AA)
    return img


def sample_hole_positions(sheet, n, caliber, rng, scenario):
    """Chọn toạ độ lỗ mới (mm). Trả về danh sách dict {x, y, overlap_group}."""
    limit = float(max(r["radius_mm"] for r in sheet.t["rings"]))
    holes = []

    def far_enough(x, y, min_dist):
        return all(math.hypot(x - h["x"], y - h["y"]) >= min_dist for h in holes)

    def rand_pos(radius_max):
        for _ in range(500):
            r = radius_max * math.sqrt(rng.uniform(0, 1))
            a = rng.uniform(0, 2 * math.pi)
            x, y = r * math.cos(a), r * math.sin(a)
            if far_enough(x, y, caliber * 2.2):
                return x, y
        raise RuntimeError("Không đặt được lỗ không chồng nhau")

    # Nhóm bắn có độ phân tán ~ 25 mm quanh một MPI ngẫu nhiên
    mpi = (rng.normal(0, 12), rng.normal(0, 12))
    n_free = n
    if scenario == "close_holes":
        x, y = mpi[0] + rng.normal(0, 10), mpi[1] + rng.normal(0, 10)
        a = rng.uniform(0, 2 * math.pi)
        d = caliber * 1.35
        holes.append({"x": x, "y": y, "group": "close"})
        holes.append({"x": x + d * math.cos(a), "y": y + d * math.sin(a), "group": "close"})
        n_free = n - 2
    elif scenario == "overlap":
        x, y = mpi[0] + rng.normal(0, 10), mpi[1] + rng.normal(0, 10)
        a = rng.uniform(0, 2 * math.pi)
        d = caliber * 0.55
        holes.append({"x": x, "y": y, "group": "overlap"})
        holes.append({"x": x + d * math.cos(a), "y": y + d * math.sin(a), "group": "overlap"})
        n_free = n - 2
    elif scenario == "miss":
        n_free = n - 1

    for _ in range(max(0, n_free)):
        for _t in range(200):
            x = mpi[0] + rng.normal(0, 22)
            y = mpi[1] + rng.normal(0, 22)
            if math.hypot(x, y) < limit * 0.92 and far_enough(x, y, caliber * 2.2):
                holes.append({"x": x, "y": y, "group": None})
                break
        else:
            x, y = rand_pos(limit * 0.9)
            holes.append({"x": x, "y": y, "group": None})

    if scenario == "miss":
        # Ngoài vòng 1 nhưng còn trong tờ giấy
        half = min(sheet.w_mm, sheet.h_mm) / 2.0
        r = rng.uniform(limit + caliber * 1.5, half - 8)
        a = rng.uniform(0, 2 * math.pi)
        holes.append({"x": r * math.cos(a), "y": r * math.sin(a), "group": "miss"})
    return holes


# --------------------------------------------------------------------------
# Ánh sáng
# --------------------------------------------------------------------------
def lighting_field(sheet, rng, strong: bool, hard_shadow: bool):
    H, W = sheet.canvas_h, sheet.canvas_w
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    gain = np.float32(rng.uniform(0.9, 1.1) if not strong else rng.uniform(0.78, 1.18))
    grad_dir = rng.uniform(0, 2 * np.pi)
    grad_amp = rng.uniform(0.02, 0.06) if not strong else rng.uniform(0.08, 0.18)
    field = gain * (
        1
        + grad_amp
        * ((xx - W / 2) * np.cos(grad_dir) + (yy - H / 2) * np.sin(grad_dir))
        / (max(H, W) / 2)
    )
    if strong:
        # Bóng mây mờ
        cxs, cys = rng.uniform(0.2, 0.8) * W, rng.uniform(0.2, 0.8) * H
        sig = rng.uniform(0.15, 0.3) * W
        blob = np.exp(-(((xx - cxs) ** 2 + (yy - cys) ** 2) / (2 * sig**2)))
        field *= 1 - rng.uniform(0.15, 0.3) * blob
    if hard_shadow:
        # Bóng đổ cứng: nửa mặt phẳng hoặc dải (cạnh sắc, mờ ~ 2 mm)
        ang = rng.uniform(0, np.pi)
        nx, ny = np.cos(ang), np.sin(ang)
        px, py = W * rng.uniform(0.35, 0.65), H * rng.uniform(0.35, 0.65)
        dist = (xx - px) * nx + (yy - py) * ny
        soft = 2.0 * sheet.ppm
        band = rng.uniform(0.0, 1.0) < 0.5
        if band:
            width = rng.uniform(15, 35) * sheet.ppm
            s = 1 / (1 + np.exp(-(dist + width / 2) / soft)) * (1 - 1 / (1 + np.exp(-(dist - width / 2) / soft)))
        else:
            s = 1 / (1 + np.exp(-dist / soft))
        field *= 1 - rng.uniform(0.35, 0.5) * s
    return field.astype(np.float32)


# --------------------------------------------------------------------------
# Camera
# --------------------------------------------------------------------------
def rotation(pitch, yaw, roll):
    cp, sp = math.cos(pitch), math.sin(pitch)
    cy, sy = math.cos(yaw), math.sin(yaw)
    cr, sr = math.cos(roll), math.sin(roll)
    rx = np.array([[1, 0, 0], [0, cp, -sp], [0, sp, cp]])
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rz = np.array([[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]])
    return rz @ ry @ rx


def camera_homography(sheet: Sheet, pose: dict) -> np.ndarray:
    """Homography canvas(px) -> ảnh chụp (px) cho một tư thế camera."""
    f = 2600.0
    img_w, img_h = IMAGE_SIZE
    cx, cy = img_w / 2.0 + pose["shift_x"], img_h / 2.0 + pose["shift_y"]
    # Điểm canvas (px) -> mm trên mặt phẳng bia, gốc là tâm canvas
    ppm = sheet.ppm
    c_w, c_h = sheet.canvas_w, sheet.canvas_h
    src = np.array([[0, 0], [c_w, 0], [c_w, c_h], [0, c_h]], np.float32)
    pts_mm = np.stack([(src[:, 0] - c_w / 2) / ppm, (src[:, 1] - c_h / 2) / ppm, np.zeros(4)], axis=1)
    R = rotation(math.radians(pose["pitch"]), math.radians(pose["yaw"]), math.radians(pose["roll"]))
    # Khoảng cách sao cho tờ giấy chiếm `fill` chiều rộng ảnh
    z0 = f * (sheet.w_mm + 2 * BOARD_MARGIN_MM) / (pose["fill"] * img_w)
    cam = (R @ pts_mm.T).T + np.array([0, 0, z0])
    proj = np.stack([f * cam[:, 0] / cam[:, 2] + cx, f * cam[:, 1] / cam[:, 2] + cy], axis=1)
    return cv2.getPerspectiveTransform(src, proj.astype(np.float32))


def jitter_pose(base: dict, rng, mag: float) -> dict:
    return {
        "pitch": base["pitch"] + rng.normal(0, 1.5 * mag),
        "yaw": base["yaw"] + rng.normal(0, 1.5 * mag),
        "roll": base["roll"] + rng.normal(0, 1.0 * mag),
        "shift_x": base["shift_x"] + rng.normal(0, 40 * mag),
        "shift_y": base["shift_y"] + rng.normal(0, 40 * mag),
        "fill": base["fill"] * (1 + rng.normal(0, 0.015 * mag)),
    }


def make_background(rng):
    w, h = IMAGE_SIZE
    bg = np.zeros((h, w, 3), np.float32)
    bg[:] = (45, 60, 70)
    bg += smooth_noise((h, w), 120, 8, rng)[..., None]
    bg += smooth_noise((h, w), 2, 4, rng)[..., None]
    return bg


def shoot(canvas, sheet, pose, light_field, background, rng, blur_sigma, noise_sigma, jpeg_q):
    """Chụp ảnh canvas với tư thế/ánh sáng cho trước. Trả về (ảnh uint8, H)."""
    lit = canvas * light_field[..., None]
    H = camera_homography(sheet, pose)
    w, h = IMAGE_SIZE
    warped = cv2.warpPerspective(lit, H, (w, h), flags=cv2.INTER_LINEAR, borderMode=cv2.BORDER_CONSTANT)
    maskc = np.ones((sheet.canvas_h, sheet.canvas_w), np.float32)
    wm = cv2.warpPerspective(maskc, H, (w, h), flags=cv2.INTER_LINEAR)
    img = warped * wm[..., None] + background * (1 - wm[..., None])
    if blur_sigma > 0:
        img = cv2.GaussianBlur(img, (0, 0), blur_sigma)
    img += rng.normal(0, noise_sigma, img.shape).astype(np.float32)
    img = np.clip(img, 0, 255).astype(np.uint8)
    ok, enc = cv2.imencode(".jpg", img, [cv2.IMWRITE_JPEG_QUALITY, int(jpeg_q)])
    assert ok
    img = cv2.imdecode(enc, cv2.IMREAD_COLOR)
    corners = cv2.perspectiveTransform(sheet.sheet_corners_canvas().reshape(-1, 1, 2), H).reshape(-1, 2)
    return img, corners, enc


# --------------------------------------------------------------------------
# Một ca kiểm thử
# --------------------------------------------------------------------------
def build_case(template, scenario, caliber, shots, idx, rng, ppm, out_dir: Path, use_aruco: bool):
    sheet = Sheet(template, ppm)
    base = render_base(sheet, rng)

    # Lỗ cũ + miếng vá + vết xước: có mặt ở CẢ HAI ảnh
    n_old = int(rng.integers(8, 16)) if scenario == "old_holes" else int(rng.integers(1, 4))
    n_patch = int(rng.integers(5, 10)) if scenario == "old_holes" else int(rng.integers(0, 2))
    limit = max(r["radius_mm"] for r in template["rings"])
    for _ in range(n_old):
        a, r = rng.uniform(0, 2 * math.pi), limit * math.sqrt(rng.uniform(0, 1)) * 1.05
        base = apply_hole(base, sheet, r * math.cos(a), r * math.sin(a), caliber * rng.uniform(0.9, 1.1), rng)
    for _ in range(n_patch):
        a, r = rng.uniform(0, 2 * math.pi), limit * math.sqrt(rng.uniform(0, 1))
        base = apply_patch(base, sheet, r * math.cos(a), r * math.sin(a), rng)
    for _ in range(int(rng.integers(2, 6)) if scenario == "old_holes" else int(rng.integers(0, 3))):
        base = random_scratch(base, sheet, rng)

    new_holes = sample_hole_positions(sheet, shots, caliber, rng, scenario)
    after = base.copy()
    for h in new_holes:
        after = apply_hole(after, sheet, h["x"], h["y"], caliber, rng)

    strong_light = scenario in ("lighting", "perspective")
    hard = scenario == "hard_shadow"
    light_b = lighting_field(sheet, rng, False, False)
    light_a = lighting_field(sheet, rng, strong_light, hard)

    if scenario == "easy" or scenario == "miss":
        base_pose = {"pitch": rng.normal(0, 2), "yaw": rng.normal(0, 2), "roll": rng.normal(0, 1),
                     "shift_x": 0.0, "shift_y": 0.0, "fill": rng.uniform(0.65, 0.78)}
    elif scenario == "perspective":
        base_pose = {"pitch": rng.choice([-1, 1]) * rng.uniform(12, 24), "yaw": rng.choice([-1, 1]) * rng.uniform(12, 24),
                     "roll": rng.uniform(-5, 5), "shift_x": rng.normal(0, 60), "shift_y": rng.normal(0, 60),
                     "fill": rng.uniform(0.6, 0.72)}
    else:
        base_pose = {"pitch": rng.normal(0, 6), "yaw": rng.normal(0, 6), "roll": rng.normal(0, 2.5),
                     "shift_x": rng.normal(0, 30), "shift_y": rng.normal(0, 30), "fill": rng.uniform(0.62, 0.75)}
    pose_b = base_pose
    pose_a = jitter_pose(base_pose, rng, 1.0 if scenario != "perspective" else 1.3)

    bg_b, bg_a = make_background(rng), make_background(rng)
    img_b, corners_b, enc_b = shoot(base, sheet, pose_b, light_b, bg_b, rng,
                                    blur_sigma=rng.uniform(0.5, 1.0), noise_sigma=rng.uniform(1.5, 3.0), jpeg_q=92)
    img_a, corners_a, enc_a = shoot(after, sheet, pose_a, light_a, bg_a, rng,
                                    blur_sigma=rng.uniform(0.5, 1.1), noise_sigma=rng.uniform(1.5, 3.5), jpeg_q=90)

    case_dir = out_dir / f"{scenario}_{idx:02d}"
    case_dir.mkdir(parents=True, exist_ok=True)
    (case_dir / "baseline.jpg").write_bytes(enc_b.tobytes())
    (case_dir / "after.jpg").write_bytes(enc_a.tobytes())

    truth = {
        "scenario": scenario,
        "template_id": template["id"],
        "caliber_mm": caliber,
        "declared_shots": shots,
        "image_size": list(IMAGE_SIZE),
        "holes": [
            {"x_mm": round(h["x"], 3), "y_mm": round(h["y"], 3), "group": h["group"]} for h in new_holes
        ],
        "sheet_corners_baseline_px": np.round(corners_b, 2).tolist(),
        "sheet_corners_after_px": np.round(corners_a, 2).tolist(),
        "corner_order": "TL,TR,BR,BL (nhìn thẳng vào bia)",
        "notes": "Toạ độ mm: gốc tại tâm vòng 10, x sang phải, y hướng lên.",
    }
    with open(case_dir / "truth.json", "w", encoding="utf-8") as f:
        json.dump(truth, f, ensure_ascii=False, indent=2)
    return case_dir


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default="tools/synthetic_out", help="thư mục xuất")
    ap.add_argument("--template", default="assets/templates/concentric_default.json")
    ap.add_argument("--per-scenario", type=int, default=2, help="số ca mỗi kịch bản")
    ap.add_argument("--scenarios", nargs="*", default=SCENARIOS, choices=SCENARIOS)
    ap.add_argument("--caliber", type=float, default=5.56, help="đường kính lỗ đạn (mm)")
    ap.add_argument("--shots", type=int, nargs="*", default=[3, 5, 10], help="số viên mỗi lượt (xoay vòng)")
    ap.add_argument("--ppm", type=float, default=8.0, help="px/mm khi vẽ tờ bia phẳng")
    ap.add_argument("--seed", type=int, default=1)
    args = ap.parse_args()

    template = load_template(Path(args.template))
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(args.seed)

    cases = []
    k = 0
    for sc in args.scenarios:
        for i in range(args.per_scenario):
            shots = args.shots[k % len(args.shots)]
            k += 1
            if sc in ("close_holes", "overlap"):
                shots = max(shots, 3)
            case = build_case(template, sc, args.caliber, shots, i, rng, args.ppm, out_dir, False)
            cases.append(case.name)
            print("Đã tạo", case)

    with open(out_dir / "index.json", "w", encoding="utf-8") as f:
        json.dump({"template": template["id"], "caliber_mm": args.caliber, "cases": cases}, f, ensure_ascii=False, indent=2)
    print(f"Xong: {len(cases)} ca trong {out_dir}")


if __name__ == "__main__":
    main()
