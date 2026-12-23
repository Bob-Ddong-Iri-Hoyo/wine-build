# Notch settings in CrossOver 26.1.0 v2

The option to keep the Wine desktop below the MacBook display notch is off
by default. You can enable it for any game in the bottle. All applications
sharing a bottle should use the same setting.

## Configure BDIH

1. Quit Steam and all games in the bottle. Wait for the bottle's Wine server
   to exit before changing the setting.
2. In BDIH launch options, add a custom environment variable named
   `WINEMAC_EXCLUDE_NOTCH` and set its value to `1`. If you launch the game
   through Steam, set the variable on the entry that starts Steam.
3. Restart the bottle. For the first test, use borderless fullscreen mode
   at the desktop resolution.
4. To turn the option off, set the value to `0` or remove the variable.
   Restart all processes in the bottle.

## Display behavior

On macOS 12 or later, Wine uses the system's `safeAreaInsets.top` when the
built-in display is the only active screen and mirroring is off. Wine keeps
its standard behavior on displays without a notch and when an external
display or Sidecar is also active. Restart the bottle after changing the
display configuration.

When the option is active, the entire Wine desktop starts below the notch.
Windowed applications use the same coordinate system. If a game requests a
resolution change, Wine adjusts the virtual resolution and leaves the
physical display mode unchanged.

The game and macOS settings determine whether the game uses a fixed rendering
resolution, adds bars to preserve its aspect ratio, or leaves the macOS
background visible on either side of the notch.

## Checks on a MacBook

- Compare the screen height reported by Windows and the game's back buffer
  dimensions before and after enabling the option.
- Check hover, click, and drag positions at the center and all four corners.
- Switch between 16:10 and 16:9. Check cursor confinement and relative mouse
  movement, then switch windows and verify that input resumes on return.
- Test with Retina mode both on and off. Connect an external display and
  confirm that Wine returns to its standard display behavior.
