# Info.plist Keys You Need

Add these to your app target `Info.plist`:

- `GIDClientID`: Your Google OAuth iOS client ID.

Also ensure URL Types contains your reversed client ID as a scheme, for example:

- `com.googleusercontent.apps.1234567890-abcdef`
