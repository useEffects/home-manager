{
  lib,
  colors,
  flavor,
  onAccent,
}:

let
  splitToggles = {
    backlight_KeyboardBrightnessToggle = "peach";
    bluetooth_BluetoothToggle = "sapphire";
    network_NMBluetoothToggle = "sapphire";
    network_NMModemToggle = "teal";
    network_NMVpnToggle = "green";
    network_NMWiredToggle = "teal";
    network_NMWirelessToggle = "teal";
    powerProfiles_PowerProfilesToggle = "lavender";
  };
  toggles = {
    autoRotate_RotationToggle = "lavender";
    darkMode_DarkModeToggle = "mauve";
    doNotDisturb_DoNotDisturbToggle = "maroon";
    nightLight_NightLightToggle = "peach";
    rfkill_RfkillToggle = "yellow";
  };
  sliderAccents = {
    "Gjs_status_brightness_BrightnessItem.quick-slider" = "yellow";
    "Gjs_status_volume_InputStreamSlider.quick-slider" = "peach";
    "Gjs_status_volume_OutputStreamSlider.quick-slider" = "mauve";
    ".keyboard-brightness-item" = "peach";
  };
  toggleStyle =
    split: type: accent:
    let
      root = "Gjs_status_${type}";
      splitRoot = "${root}.quick-toggle-has-menu";
      toggle = if split then "${splitRoot} .quick-toggle" else "${root}.quick-toggle";
      buttons = [ toggle ] ++ lib.optional split "${splitRoot} .quick-toggle-menu-button";
      checked = lib.concatMapStringsSep ",\n" (
        button:
        lib.concatMapStringsSep ",\n" (state: "${button}${state}") [
          ":checked"
          ":checked:hover"
          ":checked:active"
        ]
      ) buttons;
      foreground = if flavor == "latte" && accent == "mauve" then colors.base else onAccent;
    in
    ''
      ${toggle} .quick-toggle-icon {
        color: ${colors.${accent}};
      }

      ${toggle}:checked .quick-toggle-icon,
      ${toggle}:insensitive .quick-toggle-icon {
        color: inherit;
      }

      ${checked} {
        background-color: ${colors.${accent}} !important;
        color: ${foreground} !important;
      }
    '';
  sliderStyle = selector: accent: ''
    ${selector} .icon-button > StIcon {
      color: ${colors.${accent}};
    }

    ${selector} .slider {
      -barlevel-active-background-color: ${colors.${accent}};
    }
  '';
in
''
  .quick-slider .slider,
  .keyboard-brightness-item .slider {
    color: ${colors.text};
    -barlevel-height: 4px;
    -barlevel-background-color: ${colors.surface1};
    -slider-handle-radius: 6px;
  }

  Gjs_status_system_PowerToggle.quick-toggle .quick-toggle-icon {
    color: ${colors.green};
  }

  Gjs_status_system_ScreenshotItem > StIcon {
    color: ${colors.sapphire};
  }

  Gjs_status_system_SettingsItem > StIcon {
    color: ${colors.blue};
  }

  Gjs_status_system_LockItem > StIcon {
    color: ${colors.mauve};
  }

  Gjs_status_system_ShutdownItem > StIcon {
    color: ${colors.red};
  }
''
+ lib.concatStrings (lib.mapAttrsToList sliderStyle sliderAccents)
+ lib.concatStrings (lib.mapAttrsToList (toggleStyle true) splitToggles)
+ lib.concatStrings (lib.mapAttrsToList (toggleStyle false) toggles)
