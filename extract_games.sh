#!/bin/bash

# Configuration file
config_file="config.txt"

# Output file
output_file="game_library.txt"

# Function to read configuration
read_config() {
    if [ ! -f "$config_file" ]; then
        echo "Error: Configuration file $config_file not found" >&2
        exit 1
    fi

    # Read Steam API key and Steam ID from config file
    STEAM_API_KEY=$(grep "^steam_api_key:" "$config_file" | cut -d' ' -f2)
    STEAM_ID=$(grep "^steam_id:" "$config_file" | cut -d' ' -f2)

    if [ -z "$STEAM_API_KEY" ] || [ -z "$STEAM_ID" ]; then
        echo "Error: Missing steam_api_key or steam_id in $config_file" >&2
        exit 1
    fi
}

# Function to check if curl and jq are installed
check_dependencies() {
    local missing_deps=()
    
    if ! command -v curl &> /dev/null; then
        missing_deps+=("curl")
    fi
    if ! command -v jq &> /dev/null; then
        missing_deps+=("jq")
    fi
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        echo "Error: Missing required dependencies: ${missing_deps[*]}"
        echo "Please install them using your package manager:"
        echo "sudo apt-get install ${missing_deps[*]}"
        exit 1
    fi
}



# Check dependencies first
check_dependencies

# Read configuration
read_config

echo "Creating game library list in $output_file"
> "$output_file"  # Clear/create the output file

echo "Analyzing available games..."



# Function to extract game titles from Epic/Heroic JSON files
extract_epic_games() {
    local file="$1"
    if [ -f "$file" ]; then
        if command -v jq &> /dev/null; then
            jq -r '.app_title // .title // empty' "$file" 2>/dev/null
        else
            grep -o '"app_title"[[:space:]]*:[[:space:]]*"[^"]*"\|"title"[[:space:]]*:[[:space:]]*"[^"]*"' "$file" | cut -d'"' -f4
        fi
    fi
}
    
# Function to get owned games via Steam Web API
get_steam_games_api() {
    echo "Fetching games list from Steam Web API..." >&2
    local response
    local api_url="https://api.steampowered.com/IPlayerService/GetOwnedGames/v0001/"
    
    # Get owned games from Steam Web API with detailed error handling
    response=$(curl -s -f -S \
        "$api_url?key=$STEAM_API_KEY&steamid=$STEAM_ID&format=json&include_appinfo=1&include_played_free_games=1" \
        2>&1)
    
    # Check curl exit status
    if [ $? -ne 0 ]; then
        echo "Error: Failed to connect to Steam API: $response" >&2
        return 1
    fi
    
    # Check if response is valid JSON
    if ! echo "$response" | jq . >/dev/null 2>&1; then
        echo "Error: Invalid JSON response from Steam API" >&2
        echo "Response: $response" >&2
        return 1
    fi
    
    # Check if the API returned an error message
    if echo "$response" | jq -e '.error' >/dev/null 2>&1; then
        local error_msg=$(echo "$response" | jq -r '.error')
        echo "Error: Steam API returned error: $error_msg" >&2
        return 1
    fi
    
    # Check if we have games in the response
    if ! echo "$response" | jq -e '.response.games' >/dev/null 2>&1; then
        echo "Error: No games found in API response" >&2
        echo "Response: $(echo "$response" | jq -c .)" >&2
        
        # Test API key and Steam ID validity
        echo "Testing API key and Steam ID..." >&2
        local test_response=$(curl -s -f "https://api.steampowered.com/ISteamUser/GetPlayerSummaries/v0002/?key=$STEAM_API_KEY&steamids=$STEAM_ID")
        if ! echo "$test_response" | jq -e '.response.players[0]' >/dev/null 2>&1; then
            echo "Error: Invalid API key or Steam ID" >&2
            echo "Please verify your:" >&2
            echo "1. Steam Web API key at https://steamcommunity.com/dev/apikey" >&2
            echo "2. Steam ID (should be a 17-digit number)" >&2
            return 1
        fi
    fi
    
    # Extract and sort game names
    echo "$response" | jq -r '.response.games[] | .name' | sort -u
}

# Steam Games
echo "Checking Steam library..."
echo "Steam Games:" > "$output_file"

# Get games from Web API
get_steam_games_api >> "$output_file"
echo "" >> "$output_file"
    
# Check Heroic's game libraries
echo "Checking Heroic libraries..."
heroic_cache="$HOME/.config/heroic/store_cache"

# Epic Games
if [ -f "$heroic_cache/legendary_library.json" ]; then
    echo "Checking Epic Games library..."
    echo "Epic Games:" >> "$output_file"
    if command -v jq &> /dev/null; then
        # Try both title and app_title fields, and handle nested structures
        jq -r '.library[]? | (.app_title // .title // empty)' "$heroic_cache/legendary_library.json" 2>/dev/null | \
        grep -v '^null$' | sort -u > "$output_file.epic"
        
        # Check alternative structure
        jq -r '.[]? | (.app_title // .title // empty)' "$heroic_cache/legendary_library.json" 2>/dev/null | \
        grep -v '^null$' | sort -u >> "$output_file.epic"
        
        # Merge and deduplicate
        if [ -f "$output_file.epic" ]; then
            cat "$output_file.epic" | sort -u >> "$output_file"
            rm "$output_file.epic"
        fi
    else
        # Fallback if jq is not available
        grep -o '"app_title"[[:space:]]*:[[:space:]]*"[^"]*"\|"title"[[:space:]]*:[[:space:]]*"[^"]*"' "$heroic_cache/legendary_library.json" | \
        cut -d'"' -f4 | sort -u >> "$output_file"
    fi
    echo "" >> "$output_file"
fi

# GOG Games
if [ -f "$heroic_cache/gog_library.json" ]; then
    echo "Checking GOG library..."
    echo "GOG Games:" >> "$output_file"
    if command -v jq &> /dev/null; then
        # Extract title from each game entry
        jq -r '.games[] | .title' "$heroic_cache/gog_library.json" 2>/dev/null | \
        grep -v '^null$' | sort -u >> "$output_file"
    else
        grep -o '"title"[[:space:]]*:[[:space:]]*"[^"]*"' "$heroic_cache/gog_library.json" | \
        cut -d'"' -f4 | sort -u >> "$output_file"
    fi
    echo "" >> "$output_file"
fi

# Amazon Games
if [ -f "$heroic_cache/nile_library.json" ]; then
    echo "Checking Amazon Games library..."
    echo "Amazon Games:" >> "$output_file"
    if command -v jq &> /dev/null; then
        # Try multiple possible JSON structures for Amazon Games
        {
            # Try games array structure
            jq -r '.games[]? | select(.title != null) | .title' "$heroic_cache/nile_library.json" 2>/dev/null
            # Try library array structure
            jq -r '.library[]? | select(.title != null) | .title' "$heroic_cache/nile_library.json" 2>/dev/null
            # Try direct game entries
            jq -r '.[]? | select(.title != null) | .title' "$heroic_cache/nile_library.json" 2>/dev/null
        } | grep -v '^null$' | sort -u >> "$output_file"
    else
        # Enhanced fallback without jq
        grep -o '"title"[[:space:]]*:[[:space:]]*"[^"]*"\|"app_title"[[:space:]]*:[[:space:]]*"[^"]*"' "$heroic_cache/nile_library.json" | \
        cut -d'"' -f4 | sort -u >> "$output_file"
    fi
    echo "" >> "$output_file"
fi



# Clean up temporary files
echo "Processing results..."
rm -f "$output_file.steam" "$output_file.heroic" 2>/dev/null

echo "Game list has been saved to $output_file"

# Count games by platform
steam_count=$(awk '/^Steam Games:/{flag=1;next}/^$/{flag=0}flag' "$output_file" | grep -v '^$' | wc -l)
epic_count=$(awk '/^Epic Games:/{flag=1;next}/^$/{flag=0}flag' "$output_file" | grep -v '^$' | wc -l)
gog_count=$(awk '/^GOG Games:/{flag=1;next}/^$/{flag=0}flag' "$output_file" | grep -v '^$' | wc -l)
amazon_count=$(awk '/^Amazon Games:/{flag=1;next}/^$/{flag=0}flag' "$output_file" | grep -v '^$' | wc -l)
total_count=$((steam_count + epic_count + gog_count + amazon_count))

echo -e "\nGames found by platform:"
echo "Steam: $steam_count games"
echo "Epic: $epic_count games"
echo "GOG: $gog_count games"
echo "Amazon: $amazon_count games"
echo "Total: $total_count games"


