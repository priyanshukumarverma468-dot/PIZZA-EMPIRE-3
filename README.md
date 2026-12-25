# Pizza Empire 3D

An original, touch-friendly 3D pizza-restaurant management game made with Godot 4. Restaurant scenery, characters, food, and interface are generated from Godot primitives and original text; no third-party art or branding is required.

## Play

Open the project in Godot 4.2 or newer and run `scenes/main.tscn` (or press **F6** after opening it). Desktop uses **WASD** or the arrow keys to move and **E** to use a nearby station. On touchscreens, use the on-screen joystick and station button. The camera and interface adapt to portrait and landscape viewports.

Customers enter, queue, and place orders automatically. Walk to each highlighted station and use its action button to prepare, bake, and serve pizzas. Collect payment at the register. Use the bottom management tabs to upgrade the kitchen, add decor, hire staff, and open the next restaurant area. Staff automate their assigned work. Game progress, staff, settings, and upgrades are saved in `user://pizza_empire_3.cfg`.

The ten restaurant stages add dining areas, capacity, and higher-value orders. The project is designed for the Godot Compatibility renderer and builds its environment procedurally at runtime, avoiding external asset downloads.

## Android APK

1. Install Godot 4.2+ and the matching Godot export templates.
2. Install/configure the Android SDK, JDK, and Android build tools in Godot's **Editor Settings → Export → Android**.
3. Open this project in the Godot editor and confirm the **Android** export preset is available.
4. Create the output directory and export a release APK:

   ```sh
   mkdir -p build
   godot --headless --path . --editor --quit
   godot --headless --path . --export-release "Android" build/PizzaEmpire3D.apk
   ```

5. Install the generated APK on a device and test touch controls, orientation changes, and save/load there.

The APK is not included; it must be exported using a local Android SDK and matching Godot export templates.
