# App icon study

Status: World in Mind was chosen on 1 January 2027 and is the app's icon.

## What the research says

- **The chip is taken.** Of 110 App Store icons compared on 1 January 2027, the nearest rivals (Silicon: Tech Tycoon, Silicon Evolution, Silicon Empire, Idle CPU, Labmaster) mostly show a chip or circuit mark on a dark field. A bright field and a character stand apart.
- **One large subject.** The icon has to be recognizable at 29 to 60 points.
- **Apple draws the glass.** The [guidelines](https://developer.apple.com/design/human-interface-guidelines/app-icons) ask for simple, filled, layered shapes, full-bleed and opaque, without text, own corners, gloss or shadows. The system adds dark, clear and tinted versions.

## Finalists

| Design | Idea | Weakness |
|---|---|---|
| [World in Mind](app-icon/world-in-mind.svg), chosen | The machine carries a living world in its head | Can suggest a snow globe |
| [First Light](app-icon/first-light.svg) | The machine looks up at the first world it made | Two subjects. The world is small at 29 points |
| [World Within](app-icon/world-within.svg) | A machine whose screen holds a world with a machine | Nearest to an old computer. Least readable when small |

The other designs are in [explored](app-icon/explored/). All are pixel art on a grid of 32 × 32 with separate `bg`, `mid` and `front` layers.

## How the icon is built

The app's icon is `ios/App/Sources/AppIcon.icon`, which Icon Composer opens. Xcode makes the flat icon for iOS 17 and 18 from it.

- **Four layers:** outline, world, body and face. The gold field is a fill, and dark mode changes it to deep violet.
- **No glass on the layers.** It draws a bright line along every pixel step. The system still lights the edge of the icon itself.
- **Clear and tinted have gray drawings of their own.** Gray versions of the colors were too faint. These drawings leave out the outline and the city lights.
