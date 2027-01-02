# OCS VR: set it up on your computer

Everything you need to get the game (and, if you want, the backend and the website) running on your own Mac or Windows PC. Part A is all you need to play and work on the game; B and C are optional.

| Part | What you get | Time |
|---|---|---|
| **A. The game** | The menus, all 30 levels and Open World, playable with the mouse | ~30 min, some of it waiting for the first import |
| B. The backend | Level scores saved to your own local Flask server | ~15 min |
| C. The website | The OCS VR site's `/capstone/ocsvr/progress/` page showing those scores | ~20 min |
| D. Building for the Quest | The Android/Quest tools | See part D |


---

## A. The game

### 1. Install Godot 4.7.2 (standard, not .NET)

Everyone uses exactly this version, so the project files don't change between computers.

| Your computer | Download | Install |
|---|---|---|
| Mac (Apple Silicon or Intel) | [Godot_v4.7.2-stable_macos.universal.zip](https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_macos.universal.zip) | Unzip and drag **Godot.app** into **Applications**. It's signed and notarized, so it should just open; if macOS blocks it, right-click → **Open**. |
| Windows | [Godot_v4.7.2-stable_win64.exe.zip](https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_win64.exe.zip) | Unzip to a folder that isn't synced by OneDrive (e.g. `C:\Godot`). Use the **x64** build, even on a Windows-on-ARM laptop: the Quest plugin has no ARM build. |

You don't need the export templates, Java or the Android SDK to play on the laptop; those are only for building the Quest app (part D).

### 2. Get the project

You need [Git](https://git-scm.com/downloads). The repo is public, so you don't have to ask anybody for access. Clone it into the `opencs` folder in your home folder, next to your other OCS repos.

**Mac** (in Terminal):

```bash
mkdir -p ~/opencs && cd ~/opencs
git clone https://github.com/Open-Coding-Society/vr-game.git
```

**Windows:** Godot is a Windows program, so keep the game on the Windows side, not inside Ubuntu (WSL). With [Git for Windows](https://git-scm.com/download/win), in PowerShell:

```powershell
mkdir "$HOME\opencs" -Force; cd "$HOME\opencs"
git clone https://github.com/Open-Coding-Society/vr-game.git
```

Is Git only in your Ubuntu? Then do it there, with your Windows user name for `YOUR_NAME`:

```bash
mkdir -p /mnt/c/Users/YOUR_NAME/opencs && cd /mnt/c/Users/YOUR_NAME/opencs
git clone https://github.com/Open-Coding-Society/vr-game.git
```

Either way it ends up in `C:\Users\YOUR_NAME\opencs\vr-game`. Keep `opencs` out of folders that iCloud or OneDrive copies.

### 3. Open and play

1. Open Godot. In the Project Manager click **Import**, choose `project.godot` in `opencs/vr-game`, and click **Import** again.
2. **Wait for the first import: about 5 to 15 minutes, once,** depending on your computer (4 minutes on a fast laptop), while Godot gets every 3D model ready for the laptop and the Quest. A bar shows how far it is. After that the project opens in seconds.
3. Click the **▶ Run Project** button at the top right. (The same as F5, on a Mac ⌘B.)
4. The home menu opens. Sign in with your OCS account, or choose **Play locally**.
5. The next page says what each way to play is for. New here? Click **Start** beside "Start with Story Mode, IRL, Act 1."
6. In a level, **press on a part, drag it, and let go** over where it belongs. If you're stuck, click **I'm stuck**: hints are free. After you finish, the game goes back to the menu once you have had time to read what the level taught, or at once with **Back to menu**.

To stop, close the game's window or click **■ Stop** beside ▶.

To play one level on its own, open its scene from the FileSystem panel (bottom left), in `scenes/build_computer/`, `scenes/setup_pc/` or `scenes/build_pc/`, and click **Run Current Scene**, the button with the film clapper near ▶. (The same as F6, on a Mac ⌘R.)

### 4. Run the checks (before you push anything)

From the `vr-game` folder. On a Mac, Godot's command-line program is inside the app; on Windows, use the `.exe` you unzipped.

```bash
# Mac
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --import
$GODOT --headless --script res://tests/run_tests.gd
$GODOT --headless --script res://tests/run_drop_tests.gd
$GODOT --headless --script res://tests/run_mode_tests.gd
$GODOT --headless --script res://tests/run_network_tests.gd
$GODOT --headless --script res://tests/run_menu_tests.gd
$GODOT --headless --script res://tests/run_save_tests.gd
$GODOT --headless --script res://tests/run_api_tests.gd
$GODOT --headless --script res://tests/run_account_tests.gd
$GODOT --headless --script res://tests/run_words_tests.gd
$GODOT --headless --script res://tests/run_tool_tests.gd
$GODOT --headless --script res://tests/run_open_world_tests.gd
$GODOT --headless --script res://tests/run_cloud_tests.gd
$GODOT --headless --script res://tests/run_room_tests.gd
$GODOT --headless --script res://tests/run_sound_tests.gd
$GODOT --headless --script res://tests/run_finale_tests.gd
$GODOT --headless --script res://tests/run_perf_tests.gd
$GODOT --headless --script res://tests/run_troubleshoot_tests.gd
$GODOT --headless --script res://tests/run_hint_tests.gd
$GODOT --headless --script res://tools/e2e_menu_flow.gd
```

```powershell
# Windows (PowerShell)
$GODOT = "C:\Godot\Godot_v4.7.2-stable_win64_console.exe"
& $GODOT --headless --import
& $GODOT --headless --script res://tests/run_tests.gd
& $GODOT --headless --script res://tests/run_drop_tests.gd
& $GODOT --headless --script res://tests/run_mode_tests.gd
& $GODOT --headless --script res://tests/run_network_tests.gd
& $GODOT --headless --script res://tests/run_menu_tests.gd
& $GODOT --headless --script res://tests/run_save_tests.gd
& $GODOT --headless --script res://tests/run_api_tests.gd
& $GODOT --headless --script res://tests/run_account_tests.gd
& $GODOT --headless --script res://tests/run_words_tests.gd
& $GODOT --headless --script res://tests/run_tool_tests.gd
& $GODOT --headless --script res://tests/run_open_world_tests.gd
& $GODOT --headless --script res://tests/run_cloud_tests.gd
& $GODOT --headless --script res://tests/run_room_tests.gd
& $GODOT --headless --script res://tests/run_sound_tests.gd
& $GODOT --headless --script res://tests/run_finale_tests.gd
& $GODOT --headless --script res://tests/run_perf_tests.gd
& $GODOT --headless --script res://tests/run_troubleshoot_tests.gd
& $GODOT --headless --script res://tests/run_hint_tests.gd
& $GODOT --headless --script res://tools/e2e_menu_flow.gd
```

Each of the seventeen suites should end with **`ALL PASSED`**, and the last one, which plays the game through its menus with real scene changes, with **`E2E PASSED`**. Read that line, not just the exit code: Godot exits with 0 even when a test script fails to load. A few `ERROR` lines are expected; they come from tests that feed in bad data on purpose.

### 5. Working on it

- Make a branch, commit, push, and open a pull request; Aryan merges. Don't push to `main`. Not in the team? Fork the repo on GitHub first and open the pull request from your fork.
- Commit as yourself and add `Co-authored-by: Phantom-deploy <154046285+Phantom-deploy@users.noreply.github.com>` for team work.
- After the first import `git status` lists about 670 new files in `models/`. Godot made them on your computer, so leave them out: add only the files you changed (`git add` with their names, not `git add .`).
- New levels are data: see "Add a level" in the [README](README.md).

---

## B. Save scores to your own backend (optional)

The game saves each finished level through the training API in [Open-Coding-Society/vr-backend](https://github.com/Open-Coding-Society/vr-backend). To see that on your computer, run the backend locally. You need Python 3.10 or newer (on Windows, do this part in WSL Ubuntu).

```bash
git clone https://github.com/Open-Coding-Society/vr-backend.git
cd vr-backend
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

Start it together with a stand-in for OCS, so you can sign in with made-up people and never type a real password on a test server:

```bash
python scripts/ocs_stand_in.py --with-backend   # the stand-in on http://localhost:8597, the backend on http://localhost:8587
```

`scripts/ocs_stand_in.py` comes with vr-backend's change to OCS accounts. If you don't have it yet, pull again. The backend it starts has a throwaway database of its own, new every time (`--keep` keeps it), and needs no `.env`.

**Point the game at both.** Either start Godot with these set:

```bash
OCSVR_API_URL=http://127.0.0.1:8587 OCSVR_OCS_URL=http://127.0.0.1:8597 /Applications/Godot.app/Contents/MacOS/Godot --path .
```

or make a settings file Godot reads on its own: `ocsvr_api.cfg` in Godot's user folder for this project (Mac: `~/Library/Application Support/Godot/app_userdata/OCSVR/`; Windows: `%APPDATA%\Godot\app_userdata\OCSVR\`):

```ini
[api]
base_url="http://127.0.0.1:8587"
ocs_url="http://127.0.0.1:8597"
```

Only addresses go in there, of servers on your own computer, never a user ID or a password. If an older guide had you put a `password` line in it, delete that line: the game no longer reads it. Delete the file to go back to the live servers.

**Sign in the way a player does:** Home > Sign in with your OCS account. The user ID is `ocs_ada`. The stand-in takes any password except the word `wrong`, which shows what a wrong one looks like. `user` is somebody whose name an older OCS VR account already has, and http://localhost:8597/stand-in lists everybody.

Finish "Unbox the PC": the success panel ends with **"Score saved to ocs_ada's progress."** To check from the command line, with both servers running:

```bash
OCSVR_API_URL=http://127.0.0.1:8587 OCSVR_OCS_URL=http://127.0.0.1:8597 OCSVR_UID=ocs_ada OCSVR_PASSWORD=anything $GODOT --headless --script res://tests/run_live_api_test.gd
```

It should end with `ALL PASSED` (it adds real sessions for `ocs_ada`). Only this test reads `OCSVR_UID` and `OCSVR_PASSWORD`, the game never does. Use the stand-in's people, not your own account.

---

## C. The website and its progress page (optional)

The OCS VR website has its own repo, [Open-Coding-Society/vr-game-frontend](https://github.com/Open-Coding-Society/vr-game-frontend). It needs the backend from part B running, plus Ruby, Bundler and Python (its [README](https://github.com/Open-Coding-Society/vr-game-frontend#readme) covers installing them).

```bash
git clone https://github.com/Open-Coding-Society/vr-game-frontend.git
cd vr-game-frontend
python3 -m venv venv && ./venv/bin/pip install -r requirements.txt
bundle install
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
make dev systems/capstone
```

Then open http://localhost:4500/capstone/ocsvr/progress/ and sign in as `admin`, an OCS VR account the stand-in makes, who can look up any learner, such as `ocs_ada`. You choose its password: start part B's servers with `STAND_IN_PASSWORD` set to a made-up one. Use `localhost`, not `127.0.0.1`, or the browser drops the sign-in.

Two gotchas:

- The site's build fails if the folder's path contains a **space** (e.g. `Application Support`). Clone it somewhere like `~/code/vr-game-frontend`.
- Without the `LANG` line, Ruby Sass stops on a text-encoding error.

---

## D. Building for the Quest

**The game has not been tried on a Quest yet,** so don't count on it for a class. Building the Android app needs the export templates, Java 17, the Android SDK and a debug keystore: Godot's own guide, [Deploying to Android](https://docs.godotengine.org/en/stable/tutorials/xr/deploying_to_android.html), has the steps. (The team also has a guide for each computer in its Drive, `OCS VR/OCSVR_Godot_Setup_macOS.md` and `OCSVR_Godot_Setup_Windows.md`.) The OpenXR settings, the Quest plugin and the "Quest" export preset are already in this repo.

---

## If something goes wrong

| Problem | Fix |
|---|---|
| Godot says the project is from another version | You have the wrong Godot. Use 4.7.2 standard. |
| The game opens but nothing happens when you press a part | Press directly on the part (the label floats above it), hold, drag, then let go. |
| Panel says "Score saved on this device. Sign in before you play to save scores to your OCS account." | Nobody is signed in. Sign in from the menu's Home page, then play. |
| "Score kept on this device." and then a reason | The score is sent later. The reason says what to fix. |
| "Wrong user ID or password. Use the ones you use on the OCS website." | It's the OCS account, not an older OCS VR one. With the stand-in, use one of its people, such as `ocs_ada`. |
| "OCS isn't answering" | With part B: the stand-in isn't running, or `ocs_url` is wrong. Else it's the Wi-Fi, or OCS is down. Godot's output says which address it tried. |
| "The OCS VR server isn't answering" (when signing in, after "Your password is right.") | The backend isn't running, or `base_url` is wrong. Godot's output says which address it tried. |
| "Your password is right, but the OCS VR server didn't take the sign-in." | The backend asks another OCS than the game does. Start both with `python scripts/ocs_stand_in.py --with-backend`, and set both addresses in the game. |
| Godot prints "isn't an https address, so nothing is sent there" | The game sends logins only over https, or to `127.0.0.1` and `localhost`. |
| "OCS VR now uses your normal OCS account" | The login kept on this device was for an older OCS VR account. Sign in with the OCS account. The game stays on the device. |
| Models look wrong or load slowly, or `run_perf_tests.gd` says textures aren't compressed | Your copy was imported before Dec 2026, with the old settings. Close Godot, run `git clean -fd models` in `vr-game` (it only removes files Godot made there; add `-n` first to see the list), then open the project again. |
| Tests print `SCRIPT ERROR` and no `ALL PASSED` | Run `--headless --import` first (after pulling new files), then run the tests again. |
