-- Example from the exported laptop; not loaded automatically.
-- Review output names, refresh rates and mirroring before use.
hl.monitor({
    output = "eDP-1",
    mode = "1920x1080@60.0",
    position = "0x0",
    scale = 1.5,
    mirror = "HDMI-A-1",
    vrr = 0
})
hl.monitor({
    output = "HDMI-A-1",
    mode = "1600x900@60.0",
    position = "1280x0",
    scale = 1,
    vrr = 0
})
