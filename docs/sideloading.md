# The iPhone app without TestFlight: Sideloadly

Until the Apple Developer Program membership is in place there is no
TestFlight. Meanwhile the app can go on your iPhone from a Windows PC with
**Sideloadly** and a free Apple ID. No Mac is needed. It works, with the
limits listed at the end.

## What you need

- **The app file**, `MarkerPost-<version>-<code>.ipa`. GitHub makes a new one
  each time the iPhone app changes: on GitHub open **Actions**, then **ios**,
  then the newest run with a green tick. Under **Artifacts**, download
  **marker-post-iphone-ipa**. That is a zip with the `.ipa` inside: unzip it.
  GitHub keeps each one for 30 days.
- **A Windows PC with Sideloadly**, from sideloadly.io.
- **iTunes and iCloud downloaded from apple.com**, not the Microsoft Store
  versions. Sideloadly's site says to uninstall the Store versions first.
- **The iPhone and its cable.** iOS 18 or later. The post on the CarPlay
  Dashboard needs iOS 26 or later.
- **An Apple ID.** Your own works. A spare free Apple ID is fine too, and
  keeps your main password out of a program that is not Apple's. Sideloadly
  says the Apple ID and password are only sent to Apple.

## Put it on the iPhone

1. Unlock the iPhone and plug it into the PC. If it asks **Trust This
   Computer?**, tap **Trust** and enter your passcode.
2. Open Sideloadly. The iPhone should appear in the **iDevice** box.
3. Drag the `.ipa` onto the Sideloadly window, or click the IPA icon and
   pick it.
4. Type the Apple ID into the **Apple account** box.
5. Leave **Advanced options** as they are. Above all, **do not tick
   "Remove Extensions"**: the post on the Lock Screen and on CarPlay lives in
   the app's extension, and would be gone.
6. Click **Start**. Type the Apple ID password when asked, and the six-digit
   code from your other Apple devices if it asks for one.
7. Wait until it says **Done**.

## The first time, on the iPhone

1. **Developer Mode.** Settings > **Privacy & Security** > **Developer Mode**
   (near the bottom) > switch on. The iPhone restarts; when it is back, tap
   **Turn On** and enter the passcode. The switch only appears once an app has
   been put on this way.
2. **Trust your Apple ID.** Settings > **General** > **VPN & Device
   Management** > under **Developer App**, tap your Apple ID > **Trust**.
3. **Open Marker Post.** Allow location **While Using the App**, with
   **Precise Location** on.

Then try it as [testing-on-device.md](testing-on-device.md) describes: start
live tracking, lock the phone to see the post on the Lock Screen (section C),
and connect to the car for CarPlay (section D).

## How this differs from the TestFlight app

- **It stops opening after 7 days.** That is Apple's rule for a free Apple ID.
  Plug in and do steps 2 to 7 again with the same `.ipa` (or a newer one) and
  the same Apple ID. The app's settings are kept. Sideloadly can also do this
  for you: turn on its automatic refresh when you put the app on, and it
  renews the app when it sees the iPhone on the cable or on the same Wi-Fi
  (the PC has to be on, and for Wi-Fi, "Sync with this iPhone over Wi-Fi"
  ticked in iTunes).
- **The home screen widgets show "No post yet".** With a free Apple ID,
  Sideloadly has to give the app a new identity, and the app and its widgets
  then cannot share the last post. The Lock Screen and CarPlay do not need
  this and work as normal.
- **Limits of a free Apple ID:** at most 3 apps put on this way at a time, and
  10 new app IDs every 7 days. Marker Post uses 2 (the app and its extension).
  Putting it on again over itself, with the same Apple ID, reuses them.
- **No automatic updates.** For a newer version, download the newest `.ipa`
  and put it on the same way.

## If something goes wrong

| What you see | What to do |
|---|---|
| The iPhone is not in the **iDevice** box | Unlock it, unplug and plug in again, tap **Trust**. If it is still missing, reinstall iTunes and iCloud from apple.com and restart the PC. |
| "You may create up to 10 App IDs every 7 days" | Wait a few days, or use another Apple ID. |
| An error about the number of apps | Delete another app that was put on this way. |
| "Untrusted Developer" when opening the app | Do step 2 of "The first time". |
| An error about Developer Mode | Do step 1 of "The first time". |
| The app opened before but now will not | The 7 days are up: put it on again. |

Sideloadly's own answers are at sideloadly.io/faq.
