# Collab

Share **one app** with a colleague on the same network, by code, without giving up
your own mouse and keyboard. Built for [Omarchy](https://omarchy.org) (Hyprland).

- Your colleague controls only the app you chose, on a separate virtual screen.
  Your cursor, keyboard focus and clipboard are never touched.
- You watch what they do live on a **workspace of its own** (the first empty one), and
  can take control at any time. On their side the session also opens on a new workspace.
- The app runs in a sandbox that sees **only the folders you pick**, either
  read-only or read-write. With no folders picked, it sees none of your files.
- You can share an app you already have open. A separate copy of it opens in the
  shared space, because Hyprland has one cursor and keyboard focus, and controlling
  your actual window would mean sharing them. Your window stays yours.
- Both machines run the same thing, so either of you can share or connect.

## Connecting

Every machine has a permanent **9-digit ID**. Every sharing session gets a fresh
**6-digit code**.

| You want to… | You | Your colleague |
|---|---|---|
| Share an app, approving the connection | Start sharing and read out the session code | Connect and enter the code. You click **Accept** |
| Let them ask first | Nothing yet | Connect and enter your ID, leaving the password empty. You click **Accept**, then pick the app |
| Let them in without asking | Set an access password and turn on **Allow access with ID + password** | Connect and enter your ID plus the password. This opens the last app you shared |

Access by password is off until you turn it on. After 5 wrong passwords from the
same address, it locks for 5 minutes.

## Using it

Click the ship in the bar, or use the keyboard:

| Key | Action |
|---|---|
| `Super + Ctrl + S` | Share an app, or manage the running session |
| `Super + Ctrl + J` | Connect to a colleague |
| `Super + Ctrl + G` | Take control / go back to view only, on your live view |

From a terminal:

```
share                                   # pick an app and folders from menus
share open                              # share a copy of one of your open apps
share start --rw ~/Work/projX -- code   # share a command directly
share focus                             # jump to your live view
share status | stop
share connect [CODE-or-ID]
share password                          # set the access password
share access on|off
```

## Install

The **TCP 15900** switch in the Collab menu shows whether hosting is open or
closed. Turning it off asks for your administrator password, ends the current
share, disables hosting at login, and blocks incoming connections. Turning it on
starts hosting again with your existing firewall permissions.

On each Omarchy machine:

```
git clone <this repo> ~/Work/collab
~/Work/collab/install.sh
```

The installer adds `wayvnc` and `tigervnc` if they're missing, links `share` and
`collabd` into `~/.local/bin`, and installs the bar plugin, the Hyprland snippet and
the `collabd` user service. It also opens TCP port 15900 in ufw to your LAN subnet
only. Run it again to update, or run `uninstall.sh` to remove it (add `--purge` to
also delete your ID and keys).

## How it works

```
 colleague                                   you
 vncviewer ─► collabd connect ══TLS:15900══► collabd ─► wayvnc (unix socket)
                                                        └─ headless sway (own seat)
                                                             └─ bubblewrap ─► the app
                                    your Hyprland, its own workspace: view-only viewer
```

- **Discovery:** each `collabd` advertises `_omacollab._tcp` over mDNS (Avahi),
  with only its ID in the record. The client finds an ID directly, and finds a
  session code by asking each Collab machine on the LAN whether it holds that code.
  If mDNS finds nothing (some office Wi-Fi blocks multicast between clients), it
  checks port 15900 on every address in the local subnet (/20 or smaller), which takes
  a few seconds.
- **Transport:** one TLS 1.3 connection carries the request and then the VNC stream
  itself, so wayvnc only ever listens on private unix sockets. The client trusts a
  machine's certificate the first time it connects (pinned per ID in
  `~/.local/share/collab/known_peers.json`) and refuses later connections if the
  certificate changes.
- **Isolation:** the shared app runs on its own headless sway compositor, with its
  own seat, no keybindings and no XWayland, inside bubblewrap. It gets a private
  home (`~/.local/share/collab/homes/<app>`), no session D-Bus, and only the
  folders you allowed.

## Limits

- Same network only. Machines find each other by mDNS, and nothing goes through
  the internet.
- Shared apps must support Wayland natively (browsers, Electron, GTK and Qt apps do).
  Chromium-based browsers skip their first-run screens automatically, because each
  sandbox starts with a fresh profile.
- No audio, and the clipboard isn't shared.
