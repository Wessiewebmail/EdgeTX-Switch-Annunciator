SWITCH ANNUNCIATOR V2.7
======================
For RadioMaster TX16S MK3 / MK3 MAX, EdgeTX 2.12.x colour screen.
December 2026

INSTALLATION
------------
1. Back up the radio's SD card before installing.
2. Unzip SwitchPanel_V2.7.zip on your PC.
3. Copy the WIDGETS/SWPANEL folder from the ZIP to the radio's existing
   WIDGETS folder. The radio must have this exact path:
       /WIDGETS/SWPANEL/main.lua
   Do not make an extra enclosing directory on the SD card.
   When upgrading, replace main.lua only; keep the existing per-model
   .a and .b configuration files in the SWPANEL folder.
4. Safely eject the SD card/USB storage and restart the radio.
5. Go to the model's UI / Screens / Setup widgets. Select a free widget
   area and choose "SwPanel". EdgeTX widget names have a 10-character limit,
   so the selector uses SwPanel and the panel title is Switch Annunciator.
   Exit the set-up.
6. Open the widget's contextual menu and select Full screen.
   Tap SETUP at its top right (or press ENTER in fullscreen).
   V2.7 accepts a valid touch-down immediately throughout the setup
   screens rather than waiting for release. If coordinates are missing
   on touch-down, a subsequent valid TAP is accepted. Duplicate releases
   cannot activate the next page. Normal controls use 80 ms between
   distinct accepted presses and 180 ms before accepting the same
   control again; keyboard timings remain 120/240 ms. Buttons are not
   interactive during the short SD load/save transaction.

DEFINE A SWITCH
---------------
1. Tap + ADD SWITCH and select 2 POSITION or 3 POSITION.
2. Move only the desired physical switch, holding its new position until
   it is detected. V2.7 supports the normal SA through SH physical switches plus SW1 through SW6
   customizable switches. For SW1-SW6 select 2 POSITION.
   If automatic detection doesn't work, tap SELECT SOURCE. The live
   source list shows SA-SH and SW1-SW6, including ACTIVE/INACTIVE states.
   Select the intended button directly.
3. Tap ENTER NAME, enter a name using the touch keyboard (up to 16 chars),
   and tap OK. Example: Mags. Tap abc to switch to lowercase and ABC
   to return to uppercase. A key highlights and types on touch-down;
   release events are not needed. Duplicate events are filtered. The
   minimum interval is 120 ms between accepted touch presses, or
   240 ms when pressing the same key twice. If a release event is the
   only event delivered, a tap with valid coordinates is supported.
   Alternatively, turn the radio's rotary encoder to highlight an
   on-screen key and press it to enter that key.
4. Tap POSITIONS. Put the physical switch in the position you want to
   call OFF, then tap CAPTURE CURRENT. Enter the description and choose
   the colour if desired. Default OFF is GREEN; default ON is RED.
5. Optionally tap AUDIO and select a WAV track (see POSITION AUDIO).
   Tap NEXT. Move the same switch to the next physical position and
   tap CAPTURE CURRENT. Enter its description and colour. For a three-
   position switch repeat for the third position.
6. Tap SAVE SWITCH on the last position. You return to the list and can
   add the next switch. Only saved switches appear in the panel.
7. Select an existing row to edit it. UP and DOWN change row order;
   DEL asks for confirmation. To change 2/3-position type, delete the
   definition and add it again. RECAPTURE learns the physical source again.
8. Tap DONE to return to the full-screen display. Return to your model's
   ordinary screens with RTN (or long-press RTN as required by EdgeTX).

Example:
    SW 01 | 2 POS | SA | MAGS
      Position 1 | actual OFF switch position | OFF | Green
      Position 2 | actual ON switch position  | ON  | Red

Capture the physical position of each state: the widget deliberately
does not assume that up or down means ON or OFF. Duplicate physical
positions are rejected. An unmapped/unavailable physical position
displays UNKNOWN with a grey indicator. 16-character mixed-case labels may be shortened
with ~ in particularly narrow zones.

POSITION AUDIO
--------------
For each switch position, a separate audio track may be selected or
left disabled. In the position editor:

1. Tap AUDIO (NO AUDIO | SELECT WAV).
2. The picker lists WAV files in the active voice directory, for
   example /SOUNDS/en/ for English. Place compatible custom WAV files
   directly in that folder, not in its SYSTEM subfolder.
3. Tap a filename to select it. PREV and NEXT change list pages.
   PREVIEW requests playback at the radio's normal WAV volume.
4. Tap USE TRACK to assign the file to this position, or NO AUDIO to
   remove an assignment. CANCEL leaves the existing selection intact.
5. Complete all positions and tap SAVE SWITCH. The audio assignment
   is saved together with the description, colour and captured position.

Example:
    Mags / OFF  / Green / ign_off.wav
    Mags / ON   / Red   / ign_on.wav
    Flaps / UP  / Green / flaps_up.wav
    Flaps / MID / Amber / flaps_mid.wav
    Flaps / DOWN / Red  / flaps_down.wav
These filenames are examples; no WAV files are bundled. Use the files
already on your radio or copy your own to the voice folder.

The widget requests one playback after a changed position has been
stable for roughly 100 ms (plus the radio's widget polling delay).
There is no repeat while the switch stays in position and no sound on
boot, model load, save, or after a long widget suspension. Automatic
audio is suppressed while editing; PREVIEW still works. If the widget
is on another main view, its background callback monitors positions
when EdgeTX invokes it. All instances of this widget on the same model
share one audio monitor to avoid duplicate requests. The native radio
volume applies. No EdgeTX special-function slots are used or changed.

A widget is not a replacement for safety-critical native alerts:
audio is only monitored while EdgeTX runs its Lua widget callbacks.
Test the alerts in every view you use. If an existing Play Track special
function announces the same switch, both can announce; disable the
duplicate only after confirming the widget behaves as expected.

The file picker caches up to the first 512 WAV filenames (up to 96 bytes
each) to bound Lua memory usage. Tracks are saved as absolute paths;
if a file is moved or renamed, choose it again. The picker does not
browse subfolders or generate sound clips. Older V1.x/V2.0 files
remain readable; once audio is saved, the new config format is not
readable by older widget versions. Back up both per-model .a/.b files
before upgrading or rolling back.

APPEARANCE
----------
From the full-screen panel, tap SETUP, then APPEARANCE.
  HEADING / LABELS: select a common colour for the panel heading, switch
    names/descriptions on the left, fuel label and footer. The status
    position text (ON/OFF/etc.) retains its own configured colour.
  BACKGROUND: select the colour of the main panel face. The instrument
    face is flat. The fuel track remains dark.
  STATUS INTENSITY: use - / + to select ORIGINAL, MEDIUM, RICH or HIGH.
    This adjusts only the status lamp backgrounds, never position text,
    status rim colour, the panel face or fuel alert colours. RICH is the
    new default; ORIGINAL matches the darker V2.4 lamp backgrounds.
  BORDER COLOR: choose one of the 15 theme colours, or ORIGINAL
    (the original slate-grey instrument edge). Colour selection is
    independent of heading, background and switch-position colours.
  BORDER THICKNESS: use - / + to select OFF (0 px) or 1 to 10 pixels.
    The border runs inside the widget edges, in both full-screen mode
    and the normal widget zone. Exceptionally tiny zones clamp the
    actual width to fit. Choose OFF to remove the border entirely.
  ORIGINAL: restores the standard colour for that individual selection.
  RESET DEFAULT: resets heading/background/border colour to ORIGINAL,
    intensity to RICH and border thickness to OFF.
  CANCEL: discards the draft; SAVE: saves the choices for this model.

The preview shows the actual chosen text and face colours, plus a
sample status lamp, 75% raised fuel gauge and your flat border. A low-contrast warning
suggests choosing a more distinct pair. Changing the heading/label colour
never changes the status legend, tinted housing or thicker status rim.
The associated switch-position colours and all fuel warning thresholds
are unchanged.
The setup menus remain in their normal readable colours.

V2.7 reads SWP1 through SWP4 configurations, with border OFF and
ORIGINAL border colour applied automatically. A nondefault border
colour or thickness is saved in SWP5 format, which older releases
cannot read. With default border settings the appropriate older
format is still used. Back up the per-model .a/.b files before
upgrading or reverting. Existing switches, fuel, audio and themes
are retained.

FUEL GAUGE
----------
In MODEL SETUP tap FUEL GAUGE. Select DISABLED, TIMER 1 or TIMER 2.
The gauge uses raised illuminated segments with proportional partial fill.
Configure the name, percentage display, normal/low/critical
colours and thresholds, then tap SAVE. The default is disabled.
The default thresholds are:
    Green: above 30%
    Amber: above 15%, at or below 30%
    Red: at or below 15%

Configure the selected EdgeTX model timer as a countdown timer with
a nonzero starting duration (e.g. 10:00), and leave Show elapsed off.
Set its normal trigger in EdgeTX yourself (e.g. throttle or switch).
This widget never starts, stops, changes or resets the timer.

Remaining % = clamp(current seconds / configured start seconds * 100,
                     0, 100), rounded to the nearest percent.
Example: 10:00 start, 07:30 remaining = 75%.
Reset the EdgeTX timer to return to 100%. At expiry the bar stays at 0%.
SET TIMER means no positive timer duration is configured.
USE COUNTDOWN means the timer has Show elapsed enabled.
The fuel gauge calculates remaining TIME as a percentage; it does not
display minutes/seconds or measure actual fuel or battery.

SCALING / CONFIGURATION
-----------------------
The panel uses the actual widget zone dimensions. It chooses native
font sizes to fit, packs its status bars at the top and matches the bar
height to the displayed characters. The fuel gauge also uses
character-height bars. It omits the ordinary heading in short
zones. V2.6 prefers a single column and only wraps when the measured
minimum row height (with space for fuel) cannot fit, even after
tightening the gaps/heading. When wrapping, the first column is filled
before the next one begins; the fuel gauge is placed below all rows. An extremely
small zone with too many switches displays USE LARGER ZONE rather than
silently hiding configured switches. Use a larger widget zone or open
the widget full screen for maximum readability.

Maximum 14 unique switches: SA-SH with two or three captured positions,
and SW1-SW6 as separate two-state customizable switches. 12 selectable
position colours. SW1-SW6 display their EdgeTX logical active/inactive
state, not whether the physical button is currently depressed. If they
are configured as a mutually exclusive group, press a different button
to capture the inactive state and the target button to capture active.
This version does not combine all six into one six-position status bar. All configurations
are tied to the EdgeTX model's filename and stored automatically in
the SWPANEL folder after SAVE SWITCH / SAVE / reorder / delete.
Two alternating per-model configuration files (.a/.b) protect the
previous saved revision during interrupted writes. V2.2 validates and
loads both revisions in bounded steps, choosing the newest valid one.
It checks a saved file by reading back the exact written bytes. Back up these files
when updating the widget or SD card. Renaming a model filename changes
its configuration key; ordinary changes to its displayed name do not.
All SwitchPanel widget instances for the same model share that model's
configuration. On a different model, start with an empty panel.

BENCH TEST BEFORE FLIGHT
-----------------------
This is a display-only aid, not an ignition interlock or a confirmation
that the aircraft actually received a command. It reports the physical
transmitter switch position (not a servo output or actual ignition
state). Remove the propeller or otherwise safely disable the power
system before testing. Verify all positions and colours match your
model's real switch assignments. Confirm timer behavior, restart the
radio, and check persistence before using it at the field.

V2.7 passed a Lua syntax check and desktop mock regression for SWP1
through SWP5 parsing/serialization, audio and fuel retention,
invalid border range rejection, appearance controls and +/- limits,
verified SD save/reload, reset/cancel, exact flat-border geometry,
compact setup text and preview bounds at 800x480 and 480x272,
and 140 panel layouts covering different border widths, zone sizes
and switch counts. Real MK3 hardware testing is still required.

API REFERENCES
--------------
https://luadoc.edgetx.org/latest/api-overview/script-types/widget-scripts/
https://luadoc.edgetx.org/latest/programming/core-concepts/data-exchange-with-the-edgetx-model-setup/
https://luadoc.edgetx.org/dev/api-reference/model-functions/model-get-timer/
https://luadoc.edgetx.org/latest/api-reference/display-lcd/lcd-size-text/
https://luadoc.edgetx.org/dev/api-reference/audio-sound/play-file/
https://luadoc.edgetx.org/dev/api-reference/filesystem/dir/
https://luadoc.edgetx.org/dev/api-reference/system/get-general-settings/
https://luadoc.edgetx.org/latest/api-overview/constants/touch-event-constants/
https://luadoc.edgetx.org/latest/api-reference/display-lcd/lcd-draw-rectangle/

DISCLAIMER – BETA SOFTWARE

This widget is currently released as beta software and is provided “AS IS”, without any express or implied warranties.

Although every effort has been made to ensure reliable operation, the software may contain bugs or unexpected behaviour. Users are responsible for verifying its correct operation before use.

To the extent permitted by applicable law, the author accepts no responsibility or liability for any damage, malfunction, loss, injury or accident arising from the use of this software.

This widget is intended as a supplementary status display and must not be relied upon as a primary flight safety or control system.

USE ENTIRELY AT YOUR OWN RISK.
