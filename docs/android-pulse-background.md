# Android: Bluetooth heart rate when the app is in the background

During an active workout, a real heart-rate strap keeps the existing Android
workout service active as a `connectedDevice` foreground service. FerroLog
requests it before connecting to the strap, even before the first set and with
the optional set/rest notification disabled. A failed initial connection
releases the pulse service. Android requires an ongoing system notification
for a foreground service. The notification does not show pulse readings and no
additional Bluetooth permission prompt is introduced.

Automatic reconnection stays enabled during temporary signal loss. Finish or
discard the workout, or disconnect the strap manually, to end heart-rate
recording; an independent rest notification is unaffected by manual disconnect.
The chart leaves real gaps intact. This is not a guarantee of capture if Android
or the user stops the app, the device loses Bluetooth, or the task is swiped away.

## Smoke test with a real strap

1. On Android (preferably 14+), start a workout and connect the strap without
   completing any sets. Check that the live chart updates.
2. Press Home and use another app for at least 30 seconds; return and check the
   plotted interval. Repeat with the screen locked. Repeat with the optional
   set/rest notification disabled. Also repeat while the strap is still
   connecting. After returning, verify that samples began before the app reopened.
3. Disconnect the strap manually before the first set. The Bluetooth service
   notification should disappear and the chart should stop updating.
4. Reconnect, briefly move out of Bluetooth range, then return. The chart should
   show the lost interval, then new readings after reconnection, with no made-up
   readings. Finish or discard the workout and check the notification stops.
5. Log a set and check that the regular rest cues and countdown still work. During
   that rest, manually disconnect the strap; the countdown should stay visible.
