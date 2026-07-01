# Splatris: Gravity Clash

A dual-perspective, territory-shifting multiplayer action-puzzle game built with the **Godot Engine 4.7+**. 

In **Splatris**, two players clash on a single 10x24 grid. Instead of playing separately, players share the same board divided by a dynamic, pulsing boundary called the **Equator**.

---

## 🎮 Gameplay & Core Concept

* **Opposing Perspectives**: 
  * **Player 1 (Neon/Cold Theme)** controls blocks falling from the **TOP down** (+Y).
  * **Player 2 (Pink/Warm Theme)** controls blocks falling from the **BOTTOM up** (-Y).
* **Dynamic Equator**: The boundary between territories starts at row 12. 
  * When Player 1 clears a line above the equator, the equator shifts **down** (P1 gains territory, restricting P2).
  * When Player 2 clears a line below/at the equator, the equator shifts **up** (P2 gains territory, restricting P1).
* **Crush Win Condition**: If a player's territory is pushed all the way to their spawn zone (Equator <= 2 for P1, or Equator >= 22 for P2), they are crushed and their opponent wins the match.

---

## 🕹️ Game Modes

### 1. 1-Player: Boss Climb (VS AI)
Face off against a competitive heuristic AI opponent that drives Player 2 (bottom-up).
* **Progressive Difficulty**: Every 5 lines you clear, the game levels up.
* **Speed & Agility**: Leveling up increases your gravity speed and scales up the AI's reaction time and speed, making it a formidable challenge.

### 2. 2-Player: Same Screen (Local)
Play local split-screen with a friend on the same keyboard.
* **Dual Cameras**: Player 1's camera is oriented normally, while Player 2's camera is rotated 180 degrees so both players view their respective pieces falling "down" from their perspective.
* **Shared Physics & World**: Both viewports share a single 2D world space in real-time.

### 3. 2-Player: Networked (Multiplayer)
Play online or over a local network using Godot's high-level multiplayer API (`ENetMultiplayerPeer`).
* **Host / Join Flow**: Host a server (listening on port `12345`) or connect to a host via IP address.
* **Authoritative Server Sync**: Host performs authoritative game state updates, line clears, and equator shifting, and broadcasts state to the client.
* **Perspective Rotation**: The client's view is automatically rotated 180 degrees to preserve the bottom-up perspective.

---

## ⌨️ Controls Reference

### Player 1 (Top-Down / Cold)
| Action | Key |
| :--- | :--- |
| **Move Left** | `Z` |
| **Move Right** | `X` |
| **Rotate Clockwise** | `'` (Apostrophe) |
| **Rotate Counter-Clockwise** | `/` (Slash) |
| **Soft Drop** | `Space` |
| **Hard Drop** | `Enter` |

### Player 2 (Bottom-Up / Warm)
*Note: In local and networked play, P2 controls are mapped to represent directional actions relative to their 180° rotated perspective.*

| Action | Key |
| :--- | :--- |
| **Move Left** | `Left Arrow` |
| **Move Right** | `Right Arrow` |
| **Rotate** | `Up Arrow` |
| **Soft Drop** | `Down Arrow` |
| **Hard Drop** | `Enter` |

---

## 🛠️ Technical Stack & Architecture

* **Engine**: Godot 4.7+
* **Language**: GDScript 2.0
* **Graphics & Rendering**:
  * **GL Compatibility** renderer.
  * Custom dynamic **Starfield Shader** (`assets/shader_starfield.gdshader`) for the space background.
  * Programmatic styling of buttons, labels, and panels to create a glowing **neon/cyberpunk aesthetic**.
  * CPUParticles2D-powered explosion bursts for line clears.
  * Smooth linear interpolation (`lerp`) of blocks and the equator boundary to ensure fluid visual transitions.
* **Audio**:
  * Dedicated sound manager autoload (`SoundManager`) handling sound effects for rotating, locking pieces, clearing lines, and game over sequences.

---

## 🚀 How to Run

1. Download and install **Godot Engine 4.7** (or compatible 4.x version).
2. Clone or download this project folder.
3. Open Godot Engine and import the project via `project.godot`.
4. Run the project (default main scene: `res://scenes/menu.tscn`).
