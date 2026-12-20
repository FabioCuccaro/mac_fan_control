# Mac Fan Control for Omarchy

A bar widget for the [Omarchy](https://omarchy.org/) shell that shows your
MacBook's fan speed and CPU temperature, graphs the last 10 minutes, and
switches between fan profiles with one click. It drives
[`mbpfan`](https://github.com/linux-on-mac/mbpfan), the standard fan daemon for
Intel Macs.

![Mac Fan Control popup](preview.png)

## Features

- Bar label with the average fan speed; it turns urgent near the profile's
  maximum temperature or when `mbpfan` is not running.
- Popup with a **temperature graph** (line) over **fan speed** (area), the
  active profile's thresholds drawn as dashed lines, and per-fan rpm.
- Four profiles, applied instantly:

  | Profile | Ramp starts | Gradual up to | Full speed |
  |---|---|---|---|
  | Quiet | 70 °C | 75 °C | 92 °C |
  | Auto | 63 °C | 66 °C | 86 °C |
  | Cool | 50 °C | 55 °C | 80 °C |
  | Max | – | – | always full speed |

- Handles any number of fans and the sysfs layout change of Linux 7.3
  (the hwmon device is found by name, not by path).
- A **Set up** button in the popup installs everything on first use.

## Requirements

- An Intel MacBook running Omarchy (`applesmc` + `coretemp` drivers).
- [`mbpfan`](https://github.com/linux-on-mac/mbpfan) (GPL-3.0), installed by
  setup from the AUR with `yay` or `paru` (Omarchy ships `yay`). If neither is
  available, install `mbpfan` yourself and run setup again.

## Install

```bash
omarchy plugin add https://github.com/FabioCuccaro/mac_fan_control.git --enable
```

Click the fan icon in the bar. If `mbpfan` or the helper is missing, the popup
shows **Set up**: it opens a terminal and runs `bin/setup`, which asks for your
sudo password once. You can also run it yourself:

```bash
~/.config/omarchy/plugins/io.github.fabiocuccaro.mac-fan-control/bin/setup
```

Update with:

```bash
omarchy plugin update io.github.fabiocuccaro.mac-fan-control
```

## Remove

Undo the system changes first (it removes the helper and the sudoers rule,
stops `mbpfan` and restores any `/etc/mbpfan.conf` you had before setup), then
remove the plugin:

```bash
~/.config/omarchy/plugins/io.github.fabiocuccaro.mac-fan-control/bin/uninstall
omarchy plugin remove io.github.fabiocuccaro.mac-fan-control
```

`mbpfan` itself stays installed; run `sudo pacman -Rns mbpfan` if you want it
gone too.

## What setup changes on your system

Changing a fan curve needs root, so the plugin keeps the privileged part tiny
and auditable:

1. `/usr/local/bin/omarchy-mbpfan-profile` (root-owned, copy of
   `libexec/omarchy-mbpfan-profile`). It accepts only `quiet`, `auto`, `cool` or `max`,
   writes `/etc/mbpfan.conf` atomically and restarts `mbpfan`.
2. `/etc/sudoers.d/omarchy-mbpfan` letting **your user** run exactly those four
   invocations without a password. Nothing else.
3. `mbpfan.service` enabled and started.

The widget itself never runs as root; it reads sysfs (`bin/fans-read`) and calls
`sudo -n` on the helper when you click a profile. The profile in use is recorded
as a `# profile = …` comment in `/etc/mbpfan.conf`.

## Customising profiles

Edit the `case` branches in `libexec/omarchy-mbpfan-profile`, then run
`bin/setup` again to reinstall the helper. Thresholds are in °C.

## Development

```bash
sh tests/test_fans_read.sh      # runs bin/fans-read against a fake sysfs tree
omarchy plugin validate .
```

Translations live in `i18n/<code>.json`; missing languages fall back to English.
Italian is included.

## License

MIT
