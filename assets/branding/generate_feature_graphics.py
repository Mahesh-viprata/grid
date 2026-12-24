import os
import math
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np

# Fonts
font_bold_path = r"C:\Windows\Fonts\segoeuib.ttf"
font_reg_path = r"C:\Windows\Fonts\segoeui.ttf"
font_semi_path = r"C:\Windows\Fonts\segoeuisl.ttf"

def get_font(path, size):
    try:
        return ImageFont.truetype(path, size)
    except:
        return ImageFont.load_default()

def create_background(w, h):
    # Base gradient: #051614 (top-left) to #0A2A27 (bottom-right)
    base = Image.new('RGBA', (w, h), (5, 22, 20, 255))
    arr = np.array(base, dtype=np.float32)
    
    # Linear vertical/diagonal dark gradient
    y_coords, x_coords = np.mgrid[0:h, 0:w]
    diag = (x_coords / w) * 0.4 + (y_coords / h) * 0.6
    
    # Color 1: #041412 -> (4, 20, 18)
    # Color 2: #0B2B28 -> (11, 43, 40)
    arr[:, :, 0] = 4 + diag * 7
    arr[:, :, 1] = 20 + diag * 23
    arr[:, :, 2] = 18 + diag * 22
    
    bg = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    
    # Add subtle glowing radial orbs
    glow_layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow_layer)
    
    # Glow 1: Cyan/Mint orb behind phones (right side)
    glow_draw.ellipse([int(w * 0.5), int(h * 0.05), int(w * 0.98), int(h * 0.95)], fill=(20, 184, 166, 45))
    # Glow 2: Emerald orb at bottom right
    glow_draw.ellipse([int(w * 0.65), int(h * 0.4), int(w * 1.1), int(h * 1.2)], fill=(16, 185, 129, 35))
    # Glow 3: Subtle teal ambient at top left behind logo
    glow_draw.ellipse([int(w * -0.1), int(h * -0.1), int(w * 0.4), int(h * 0.6)], fill=(13, 148, 136, 30))
    
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(int(h * 0.18)))
    bg.paste(glow_layer, (0, 0), glow_layer)
    
    # Add subtle grid lines in background (HostelGrid theme)
    grid_layer = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    grid_draw = ImageDraw.Draw(grid_layer)
    grid_spacing = int(h * 0.08)
    for x in range(0, w, grid_spacing):
        grid_draw.line([(x, 0), (x, h)], fill=(255, 255, 255, 6), width=1)
    for y in range(0, h, grid_spacing):
        grid_draw.line([(0, y), (w, y)], fill=(255, 255, 255, 6), width=1)
        
    bg.paste(grid_layer, (0, 0), grid_layer)
    return bg

def make_phone_mockup(screenshot_path, target_h):
    ss = Image.open(screenshot_path)
    w_orig, h_orig = ss.size
    aspect = w_orig / h_orig
    
    screen_h = int(target_h * 0.94)
    screen_w = int(screen_h * aspect)
    
    pad = int(target_h * 0.03)
    frame_w = screen_w + pad * 2
    frame_h = screen_h + pad * 2
    
    corner_r = int(frame_w * 0.14)
    
    # Create phone container
    phone = Image.new('RGBA', (frame_w, frame_h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(phone)
    
    # Outer dark titanium bezel
    draw.rounded_rectangle([0, 0, frame_w - 1, frame_h - 1], radius=corner_r, fill=(24, 32, 30, 255), outline=(52, 211, 153, 120), width=3)
    # Inner bezel
    draw.rounded_rectangle([pad - 2, pad - 2, frame_w - pad + 1, frame_h - pad + 1], radius=corner_r - 4, fill=(10, 15, 14, 255))
    
    # Screenshot content with rounded corners
    ss_resized = ss.resize((screen_w, screen_h), Image.Resampling.LANCZOS)
    ss_mask = Image.new('L', (screen_w, screen_h), 0)
    ss_draw = ImageDraw.Draw(ss_mask)
    ss_draw.rounded_rectangle([0, 0, screen_w - 1, screen_h - 1], radius=corner_r - 6, fill=255)
    
    phone.paste(ss_resized, (pad, pad), ss_mask)
    
    # Dynamic notch / camera pill at top center
    notch_w = int(screen_w * 0.24)
    notch_h = int(pad * 0.7)
    notch_x = (frame_w - notch_w) // 2
    draw.rounded_rectangle([notch_x, pad + 6, notch_x + notch_w, pad + 6 + notch_h], radius=notch_h // 2, fill=(0, 0, 0, 240))
    
    # Subtle glass reflection
    sheen = Image.new('RGBA', (frame_w, frame_h), (0, 0, 0, 0))
    sheen_draw = ImageDraw.Draw(sheen)
    sheen_draw.polygon([(0, 0), (frame_w, 0), (0, int(frame_h * 0.4))], fill=(255, 255, 255, 20))
    
    # Clip sheen to phone alpha
    sheen_clipped = Image.composite(sheen, Image.new('RGBA', (frame_w, frame_h), (0, 0, 0, 0)), phone.split()[3])
    phone = Image.alpha_composite(phone, sheen_clipped)
    
    # Drop shadow
    shadow_pad = int(target_h * 0.15)
    shadow_w = frame_w + shadow_pad * 2
    shadow_h = frame_h + shadow_pad * 2
    shadow = Image.new('RGBA', (shadow_w, shadow_h), (0, 0, 0, 0))
    s_draw = ImageDraw.Draw(shadow)
    s_draw.rounded_rectangle(
        [shadow_pad, shadow_pad + 12, shadow_pad + frame_w, shadow_pad + frame_h + 12],
        radius=corner_r + 4,
        fill=(0, 0, 0, 160)
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(shadow_pad * 0.4))
    
    final_container = Image.new('RGBA', (shadow_w, shadow_h), (0, 0, 0, 0))
    final_container.paste(shadow, (0, 0), shadow)
    final_container.paste(phone, (shadow_pad, shadow_pad), phone)
    
    return final_container, (shadow_pad, shadow_pad)

def create_badge(text, font, bg_color, text_color, border_color):
    bbox = font.getbbox(text)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    pad_x = 24
    pad_y = 12
    bw = tw + pad_x * 2
    bh = th + pad_y * 2
    badge = Image.new('RGBA', (bw, bh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(badge)
    draw.rounded_rectangle([0, 0, bw - 1, bh - 1], radius=bh // 2, fill=bg_color, outline=border_color, width=2)
    draw.text((pad_x, pad_y - bbox[1]), text, font=font, fill=text_color)
    return badge

def build_combined_feature_graphic(out_path):
    W, H = 2048, 1000  # High-res master canvas (2x of 1024x500)
    canvas = create_background(W, H)
    
    # Load 3 screenshots
    dir_ss = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\assets\playstore_screenshots"
    ss1_path = os.path.join(dir_ss, "01_dashboard_overview.png")
    ss2_path = os.path.join(dir_ss, "02_visual_bed_matrix.png")
    ss3_path = os.path.join(dir_ss, "03_rent_dues_tracker.png")
    
    # Target heights for phones
    h_main = int(H * 0.92)  # Primary center phone (Bed Matrix)
    h_side = int(H * 0.80)  # Secondary side phones
    
    phone1_cont, p1_offset = make_phone_mockup(ss1_path, h_side)
    phone2_cont, p2_offset = make_phone_mockup(ss2_path, h_main)
    phone3_cont, p3_offset = make_phone_mockup(ss3_path, h_side)
    
    # Paste Phone 1 (Back Left of phone cluster)
    x1 = int(W * 0.50) - p1_offset[0]
    y1 = int(H * 0.16) - p1_offset[1]
    canvas.paste(phone1_cont, (x1, y1), phone1_cont)
    
    # Paste Phone 3 (Back Right of phone cluster)
    x3 = int(W * 0.77) - p3_offset[0]
    y3 = int(H * 0.18) - p3_offset[1]
    canvas.paste(phone3_cont, (x3, y3), phone3_cont)
    
    # Paste Phone 2 (Center Foreground - Elevated)
    x2 = int(W * 0.61) - p2_offset[0]
    y2 = int(H * 0.08) - p2_offset[1]
    canvas.paste(phone2_cont, (x2, y2), phone2_cont)
    
    # Left Column: Branding, Logo, Titles, Value Props
    # Load 3D App Icon
    logo_path = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\assets\branding\hostelgrid-playstorelogo-512.png"
    if os.path.exists(logo_path):
        logo_im = Image.open(logo_path).resize((180, 180), Image.Resampling.LANCZOS)
        # Apply rounded squircle mask to logo
        l_mask = Image.new('L', (180, 180), 0)
        l_draw = ImageDraw.Draw(l_mask)
        l_draw.rounded_rectangle([0, 0, 179, 179], radius=40, fill=255)
        
        # Shadow for logo
        l_shadow = Image.new('RGBA', (220, 220), (0, 0, 0, 0))
        ls_draw = ImageDraw.Draw(l_shadow)
        ls_draw.rounded_rectangle([20, 24, 200, 204], radius=42, fill=(0, 0, 0, 140))
        l_shadow = l_shadow.filter(ImageFilter.GaussianBlur(16))
        
        canvas.paste(l_shadow, (70, 70), l_shadow)
        canvas.paste(logo_im, (90, 90), l_mask)
    
    draw = ImageDraw.Draw(canvas)
    
    # Category tag
    font_tag = get_font(font_bold_path, 28)
    draw.text((310, 115), "SMART HOSTEL & PG OPERATIONS", font=font_tag, fill=(52, 211, 153, 230))
    
    # Brand title: HostelGrid
    font_title = get_font(font_bold_path, 88)
    draw.text((310, 155), "HostelGrid", font=font_title, fill=(255, 255, 255, 255))
    
    # Subtitle
    font_sub = get_font(font_semi_path, 46)
    draw.text((95, 340), "Visual PG & Hostel Management", font=font_sub, fill=(241, 245, 249, 255))
    
    # Description lines
    font_desc = get_font(font_reg_path, 32)
    draw.text((95, 415), "Eliminate Khata registers, spreadsheet chaos & missed rent.", font=font_desc, fill=(148, 163, 184, 240))
    draw.text((95, 460), "Real-time room inventory, dues alerts & WhatsApp receipts.", font=font_desc, fill=(148, 163, 184, 240))
    
    # Badges / Highlights
    font_badge = get_font(font_bold_path, 28)
    badge1 = create_badge("Visual 2D Bed Matrix", font_badge, (15, 45, 40, 200), (52, 211, 153, 255), (16, 185, 129, 140))
    badge2 = create_badge("Rent Dues & Late Fees", font_badge, (15, 45, 40, 200), (52, 211, 153, 255), (16, 185, 129, 140))
    badge3 = create_badge("1-Tap WhatsApp Receipts", font_badge, (15, 45, 40, 200), (52, 211, 153, 255), (16, 185, 129, 140))
    badge4 = create_badge("100% Offline-First SQLite", font_badge, (20, 35, 45, 200), (56, 189, 248, 255), (14, 165, 233, 140))
    
    canvas.paste(badge1, (95, 560), badge1)
    canvas.paste(badge2, (95 + badge1.width + 20, 560), badge2)
    canvas.paste(badge3, (95, 640), badge3)
    canvas.paste(badge4, (95 + badge3.width + 20, 640), badge4)
    
    # Security / Trust bar at bottom
    font_trust = get_font(font_reg_path, 26)
    draw.text((95, 870), "🔒 Zero Cloud Vendor Lock-in   •   On-Device Data Authority   •   ₹0 SMS Cost", font=font_trust, fill=(100, 116, 139, 220))
    
    # Downsample from 2048x1000 to exact 1024x500 with LANCZOS
    final_1024 = canvas.resize((1024, 500), Image.Resampling.LANCZOS)
    final_1024.convert('RGB').save(out_path, format='PNG', optimize=True)
    print(f"Successfully created: {out_path} ({os.path.getsize(out_path)} bytes)")

def build_single_screen_graphic(ss_path, title, subtitle, bullets, out_path):
    W, H = 2048, 1000
    canvas = create_background(W, H)
    
    # Right side: Single prominent phone
    h_phone = int(H * 0.94)
    phone_cont, p_offset = make_phone_mockup(ss_path, h_phone)
    
    px = int(W * 0.65) - p_offset[0]
    py = int(H * 0.05) - p_offset[1]
    canvas.paste(phone_cont, (px, py), phone_cont)
    
    # Left side: Branding & Feature Details
    logo_path = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\assets\branding\hostelgrid-playstorelogo-512.png"
    if os.path.exists(logo_path):
        logo_im = Image.open(logo_path).resize((140, 140), Image.Resampling.LANCZOS)
        l_mask = Image.new('L', (140, 140), 0)
        l_draw = ImageDraw.Draw(l_mask)
        l_draw.rounded_rectangle([0, 0, 139, 139], radius=32, fill=255)
        
        l_shadow = Image.new('RGBA', (180, 180), (0, 0, 0, 0))
        ls_draw = ImageDraw.Draw(l_shadow)
        ls_draw.rounded_rectangle([16, 20, 164, 168], radius=34, fill=(0, 0, 0, 140))
        l_shadow = l_shadow.filter(ImageFilter.GaussianBlur(14))
        
        canvas.paste(l_shadow, (80, 80), l_shadow)
        canvas.paste(logo_im, (100, 100), l_mask)
        
    draw = ImageDraw.Draw(canvas)
    
    font_brand = get_font(font_bold_path, 60)
    draw.text((270, 135), "HostelGrid", font=font_brand, fill=(255, 255, 255, 255))
    
    font_title = get_font(font_bold_path, 54)
    draw.text((100, 310), title, font=font_title, fill=(52, 211, 153, 255))
    
    font_sub = get_font(font_semi_path, 38)
    draw.text((100, 385), subtitle, font=font_sub, fill=(241, 245, 249, 240))
    
    # Bullets
    font_bullet = get_font(font_reg_path, 32)
    y_b = 480
    for b in bullets:
        draw.text((100, y_b), f"✓   {b}", font=font_bullet, fill=(203, 213, 225, 240))
        y_b += 60
        
    # Badges
    font_badge = get_font(font_bold_path, 28)
    b1 = create_badge("Instant Setup", font_badge, (15, 45, 40, 200), (52, 211, 153, 255), (16, 185, 129, 140))
    b2 = create_badge("100% Offline SQLite", font_badge, (20, 35, 45, 200), (56, 189, 248, 255), (14, 165, 233, 140))
    canvas.paste(b1, (100, 780), b1)
    canvas.paste(b2, (100 + b1.width + 20, 780), b2)
    
    final_1024 = canvas.resize((1024, 500), Image.Resampling.LANCZOS)
    final_1024.convert('RGB').save(out_path, format='PNG', optimize=True)
    print(f"Successfully created: {out_path} ({os.path.getsize(out_path)} bytes)")

if __name__ == '__main__':
    base_dir = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\assets\branding"
    ss_dir = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\assets\playstore_screenshots"
    
    # 1. Master Composite (Showcasing 1, 2, and 3 together)
    master_path = os.path.join(base_dir, "playstore-feature-graphic-1024x500.png")
    build_combined_feature_graphic(master_path)
    
    # 2. Individual Graphic 1: Dashboard Overview
    g1_path = os.path.join(base_dir, "feature-graphic-1-dashboard.png")
    build_single_screen_graphic(
        os.path.join(ss_dir, "01_dashboard_overview.png"),
        "Real-Time Property Dashboard",
        "Floor KPIs, Bed Occupancy & Unpaid Dues",
        [
            "Instant floor occupancy & vacant bed count",
            "60-second rapid resident walk-in admission",
            "Real-time pending dues queue & notice pipeline"
        ],
        g1_path
    )
    
    # 3. Individual Graphic 2: Visual Bed Matrix
    g2_path = os.path.join(base_dir, "feature-graphic-2-bedmatrix.png")
    build_single_screen_graphic(
        os.path.join(ss_dir, "02_visual_bed_matrix.png"),
        "Visual 2D Bed Allocation Matrix",
        "Floor-by-Floor Interactive Room Grid",
        [
            "Color-coded: Vacant, Occupied, Vacating & Hold",
            "Prevent double-bookings with instant status locks",
            "Tap any bed for resident details & instant actions"
        ],
        g2_path
    )
    
    # 4. Individual Graphic 3: Rent Dues Tracker
    g3_path = os.path.join(base_dir, "feature-graphic-3-dues.png")
    build_single_screen_graphic(
        os.path.join(ss_dir, "03_rent_dues_tracker.png"),
        "Rent Dues & Collections Engine",
        "Automated Late Fines & 1-Tap WhatsApp",
        [
            "Automatic rolling cycle & configurable late fines",
            "Promise-to-Pay (PTP) tracking with target commitments",
            "1-tap native WhatsApp receipts (₹0 SMS vendor costs)"
        ],
        g3_path
    )
    
    # Also update the static site public folder copy
    site_pub = r"d:\GitRepo\agentic_herdr_setup\projects\hostelGrid\web-theme-refernce\static-site-builder-main\static-site-builder-main\public\playstore-feature-graphic-1024x500.png"
    if os.path.exists(os.path.dirname(site_pub)):
        import shutil
        shutil.copyfile(master_path, site_pub)
        print("Updated static site public feature graphic.")
