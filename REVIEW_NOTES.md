# App Store Review Notes

Two separate fields in App Store Connect. Copy each block into the matching
place. Everything inside the code blocks is ready to paste as-is.

---

## 1. In-App Purchase → Review Notes

Paste into the **Review Notes** field of the in-app purchase
`com.kuroki.cursorhalo.pro`.

```
PRODUCT
Type: Non-Consumable
Product ID: com.kuroki.cursorhalo.pro
Name: Unlock everything

WHAT IT UNLOCKS
The app is free to download and fully usable without any purchase. The free
tier draws a translucent highlight around the mouse pointer while the user
holds a modifier key (Option by default), in the default yellow, at three
sizes. This is a complete, working feature — not a demo and not a time trial.

The one-time purchase unlocks four additional things:
1. Spotlight — dims everything except a soft circle around the pointer.
2. Click ripple — a ring expands from the pointer on each left click.
3. Four additional highlight colours (red, blue, green, white).
4. Two additional display modes: always on, and toggle with a shortcut.

HOW TO REACH THE PURCHASE SCREEN
1. Launch the app. It has no Dock icon and no window by design — it is a menu
   bar utility. Look for the dashed-circle icon on the right-hand side of the
   menu bar, next to the clock.
2. Click that icon. A settings panel opens.
3. The purchase card is at the bottom of the panel, under the heading
   "Unlock everything". It shows the price and an "Unlock" button.
4. "Restore purchase" sits directly under the Unlock button. After a purchase
   it moves to the bottom-left corner of the same panel.

Locked controls stay visible but greyed out with a small padlock, so the
reviewer can see exactly what the purchase adds before buying.

IMPLEMENTATION
- StoreKit 2. The entitlement is read from Transaction.currentEntitlements.
- Transaction.updates is observed from launch, so purchases made on another
  Mac, Ask to Buy approvals, and refunds are all applied automatically.
- No account, no login, no server of our own, and no network requests other
  than StoreKit's own traffic.
- Restore is implemented with AppStore.sync() followed by a fresh entitlement
  check.
- No subscription, no auto-renewal, no consumables. One purchase, permanent.
```

---

## 2. App Review Information → Notes

Paste into the app-level **Notes** field. Without this the reviewer will
launch the app and see nothing happen.

```
This is a menu bar utility. It intentionally has NO Dock icon, NO main window
and NO launch screen (LSUIElement is set to YES). If the app appears to do
nothing after launch, that is expected — please follow the steps below.

HOW TO TEST
1. Launch the app.
2. Look at the right-hand side of the menu bar, near the clock, for a
   dashed-circle icon. Click it to open the settings panel.
3. The "Display" row is set to "While held". Hold the Option key and move the
   mouse: a translucent yellow disc follows the pointer. Release Option and it
   disappears.
4. Everything else is configured from the same panel: colour, size, the key to
   hold, spotlight, and the click ripple.
5. To quit, use the "Quit" button at the bottom right of the panel.

PERMISSIONS
The app requests no permissions at all. There is no Accessibility prompt and
no Screen Recording prompt. Pointer position and modifier key state are read
with NSEvent.mouseLocation and NSEvent.modifierFlags; clicks are observed with
NSEvent.addGlobalMonitorForEvents for mouse events only; the global shortcut
uses Carbon RegisterEventHotKey. None of these require user authorisation. No
CGEventTap is used, and no keystrokes are ever read or recorded.

PRIVACY
The app is fully offline. It collects nothing, stores nothing outside its own
sandboxed preferences, and makes no network requests other than StoreKit's.
There is no account and no analytics SDK.

THE OVERLAY WINDOW
The highlight is drawn in a borderless, transparent, click-through window
(ignoresMouseEvents = YES) at NSWindow.Level.screenSaver, so it stays visible
above full-screen apps and appears in screen shares and recordings. It never
receives or blocks input.

IN-APP PURCHASE
The app is free and usable without buying anything. A single non-consumable
purchase (com.kuroki.cursorhalo.pro) unlocks the spotlight, the click ripple,
four extra colours and two extra display modes. The purchase card is at the
bottom of the settings panel, with a Restore button directly beneath it.

CONTACT
kurokikenjikk@gmail.com
```

---

## Before submitting

- [ ] Attach a screenshot to the in-app purchase itself — the settings panel with the purchase card visible. Submissions without one are rejected.
- [ ] Submit the in-app purchase **together with** the first app version, not afterwards.
- [ ] Confirm the product ID matches in all three places: App Store Connect, `Store.swift`, and `CursorHalo.storekit`.
- [ ] Answer the privacy questionnaire with "Data Not Collected".
- [ ] Set the app's primary language to English, with Japanese as an additional localisation.
