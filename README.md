# Linux Gaming Backlog Assistant (LGBA)

## Overview

Many of us have accumulated large libraries of games across multiple launchers, but deciding what to play next can be overwhelming. **Linux Gaming Backlog Assistant** helps you collect a complete list of your owned games from Steam, Heroic (Epic, GOG, Amazon), and outputs them to a text file. This file can then be used with a Large Language Model (LLM) to get personalized recommendations based on your preferences and online data.

## Features

- Extracts all owned games from Steam (using the Steam Web API)
- Extracts all owned games from Heroic Launcher (Epic, GOG, Amazon) caches
- Outputs a categorized list to `game_library.txt`
- Designed for further analysis and recommendations with LLMs

## Requirements & Assumptions

- **Linux** system (tested on Ubuntu, Arch, Fedora)
- **Steam** and **Heroic Launcher** installed and synced
- **Bash** scripting environment
- **jq** and **curl** installed (`sudo apt install jq curl`)
- Steam Web API key and Steam ID (see below)
- Heroic must be run at least once to sync your libraries

## Setup

1. **Clone the repository:**
   ```bash
   git clone https://github.com/YOUR_USERNAME/linux-gaming-backlog-assistant.git
   cd linux-gaming-backlog-assistant
   ```

2. **Install dependencies:**
   ```bash
   sudo apt install jq curl
   ```

3. **Configure your credentials:**
   - Copy `config_example.txt` to `config.txt`
   - Edit `config.txt` and add your Steam API key and Steam ID

   ```
   cp config_example.txt config.txt
   nano config.txt
   ```

   - To get your Steam API key, visit: https://steamcommunity.com/dev/apikey
   - Your Steam ID is a 17-digit number (find it at https://steamid.io/)

4. **Run the script:**
   ```bash
   bash extract_games.sh
   ```

   The script will generate `game_library.txt` with all your games.

## Usage

After generating `game_library.txt`, you can use it with an LLM (like ChatGPT, Claude, etc.):

- Tell the LLM which games you’ve enjoyed from your library.
- Ask for recommendations on what to play next, based on your preferences and online data.

## Example Workflow

1. Generate your game list.
2. Paste the list into your favorite LLM.
3. Tell the LLM which games you liked/disliked.
4. Get suggestions for your next game to play!

## License

This project is licensed under the [Eclipse Public License](https://www.eclipse.org/legal/epl-2.0/).

---

## Contributing

Pull requests and issues are welcome!

---

## Disclaimer

This tool is provided as-is. Please do not share your Steam API key or personal information publicly.
