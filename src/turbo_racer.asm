
; Project:      Turbo Racer x86 - Console Racing Car Game (COAL Final Project)
; Student Name: Measam Raza
; Roll Number:  23I2636
; Section:      AI5A
; Target:       MASM 6.15 / Visual Studio Win32 (32-bit x86) with Irvine32
; Console Size: 120 columns x 30 rows

INCLUDE Irvine32.inc

; Win32 Beep API prototype (kernel32.lib) called manually via push + call
Beep PROTO STDCALL, :DWORD, :DWORD


;                              CONSTANTS

SCREEN_WIDTH        EQU 120
SCREEN_HEIGHT       EQU 30
FRAME_DELAY_MS      EQU 35              ; ~28.5 FPS race loop tick

NUM_CARS            EQU 5               ; 0 = Player, 1..4 = Opponents
TOTAL_LAPS          EQU 3               ; 3 laps per level

MAX_COINS           EQU 14              ; Max coins in Level 2
MAX_OBSTACLES       EQU 6               ; Max obstacles in Level 2
MAX_BOOSTERS        EQU 2               ; Speed boosters per lap
MAX_SHIELDS         EQU 1               ; Bonus shield power-up per lap

CAR_START_Y         EQU 24              ; Cars occupy rows 24..26 behind line 27
FINISH_LINE_Y       EQU 2               ; Checkered finish line row
TRACK_TOP_Y         EQU 3               ; First open road row below finish
TRACK_BOT_Y         EQU 26              ; Last road row above starting line
START_LINE_Y        EQU 27              ; Red starting line row
ITEM_MIN_Y          EQU 4               ; Earliest spawn row for items
ITEM_MAX_Y          EQU 22              ; Latest spawn row for items

ACCUM_THRESHOLD     EQU 100             ; Vertical accumulator step per row
BOOST_TICKS         EQU 85              ; ~3.0 seconds at 35 ms/tick
SLOW_TICKS          EQU 57              ; ~2.0 seconds at 35 ms/tick
COL_COOLDOWN_TICKS  EQU 18              ; Prevents repeated penalty spam
WALL_COOLDOWN_TICKS EQU 14              ; Prevents wall-hold penalty spam
LAP_GRACE_TICKS     EQU 24              ; Spawn protection after lap wrap

; Scoring constants
SCORE_COIN          EQU 10
SCORE_LAP           EQU 50
PENALTY_CAR         EQU -15
PENALTY_OBSTACLE    EQU -10
PENALTY_BOUNDARY    EQU -5
RANK_BONUS_1        EQU 200
RANK_BONUS_2        EQU 150
RANK_BONUS_3        EQU 100
RANK_BONUS_4        EQU 50
RANK_BONUS_5        EQU 0

; Level 1 (Grassy) geometry: width = 44 (cols 38..81)
L1_WIDTH            EQU 44
L1_LEFT             EQU 38
L1_RIGHT            EQU 81
L1_COINS            EQU 8
L1_OBSTACLES        EQU 3

; Level 2 (Desert) geometry: width = 32 (cols 44..75)
L2_WIDTH            EQU 32
L2_LEFT             EQU 44
L2_RIGHT            EQU 75
L2_COINS            EQU 14
L2_OBSTACLES        EQU 6

; Item types for DrawItem / EraseRestore
ITEM_NONE           EQU 0
ITEM_COIN           EQU 1
ITEM_OBSTACLE       EQU 2
ITEM_BOOSTER        EQU 3
ITEM_SHIELD         EQU 4

; Scan / Virtual key codes (from ReadKey)
SCAN_UP             EQU 48h
SCAN_DOWN           EQU 50h
SCAN_LEFT           EQU 4Bh
SCAN_RIGHT          EQU 4Dh

; CP437 box-drawing & block character codes (ASCII-safe hex constants)
CH_FULL_BLK         EQU 0DBh
CH_DARK_SHD         EQU 0B2h
CH_MED_SHD          EQU 0B1h
CH_LITE_SHD         EQU 0B0h
CH_V_LINE           EQU 0B3h
CH_DBL_TL           EQU 0C9h
CH_DBL_TR           EQU 0BBh
CH_DBL_BL           EQU 0C8h
CH_DBL_BR           EQU 0BCh
CH_DBL_H            EQU 0CDh
CH_DBL_V            EQU 0BAh
CH_CHECKER          EQU 0DBh

; Combined color attributes (fg + bg * 16)
ATTR_DEFAULT        EQU (lightGray + black * 16)
ATTR_HUD_BAR        EQU (white + black * 16)
ATTR_HUD_SUB        EQU (lightGray + black * 16)
ATTR_TITLE_GOLD     EQU (yellow + black * 16)
ATTR_TITLE_CYAN     EQU (lightCyan + black * 16)
ATTR_TITLE_RED      EQU (lightRed + black * 16)
ATTR_TITLE_GREEN    EQU (lightGreen + black * 16)
ATTR_BOX_BORDER     EQU (lightCyan + blue * 16)
ATTR_BOX_FILL       EQU (white + blue * 16)
ATTR_ERR_TEXT       EQU (lightRed + black * 16)

ATTR_GRASS_A        EQU (lightGreen + green * 16)
ATTR_GRASS_B        EQU (green + green * 16)
ATTR_TREE_TOP       EQU (lightGreen + green * 16)
ATTR_TREE_TRUNK     EQU (yellow + brown * 16)

ATTR_DESERT_A       EQU (yellow + brown * 16)
ATTR_DESERT_B       EQU (brown + brown * 16)
ATTR_CACTUS         EQU (lightGreen + brown * 16)
ATTR_ROCK           EQU (lightGray + brown * 16)

ATTR_CURB_A         EQU (white + red * 16)
ATTR_CURB_B         EQU (red + white * 16)
ATTR_CURB_D_A       EQU (yellow + red * 16)
ATTR_CURB_D_B       EQU (red + yellow * 16)

ATTR_ROAD           EQU (lightGray + gray * 16)
ATTR_LANE_DASH      EQU (white + gray * 16)
ATTR_FINISH_W       EQU (black + white * 16)
ATTR_FINISH_B       EQU (white + black * 16)
ATTR_START_LINE     EQU (lightRed + red * 16)

ATTR_COIN           EQU (yellow + brown * 16)
ATTR_OBSTACLE       EQU (yellow + red * 16)
ATTR_BOOSTER        EQU (lightCyan + blue * 16)
ATTR_SHIELD         EQU (white + cyan * 16)

ATTR_CAR_TIRE       EQU (black + gray * 16)
ATTR_CAR_SHIELD     EQU (lightCyan + lightRed * 16)


;                              DATA SEGMENT

.data

; -------------------- Console & Persistence Data --------------------
consoleTitleStr     BYTE "Turbo Racer x86 - 23I2636 Measam Raza (AI5A)", 0
scoreFileName       BYTE "highscore.txt", 0
defaultNoneStr      BYTE "None", 0
defaultPlayerStr    BYTE "Racer", 0

cursorInfoData      CONSOLE_CURSOR_INFO <20, 0>
csbiBuf             CONSOLE_SCREEN_BUFFER_INFO <>
consoleWin120x30    SMALL_RECT <0, 0, 119, 29>
stdOutHandle        DWORD 0

fileReadBuf         BYTE 128 DUP(0)
fileWriteBuf        BYTE 128 DUP(0)
tempNumBuf          BYTE 32 DUP(0)
formatBuf           BYTE 80 DUP(0)

highScore           DWORD 0
highScoreName       BYTE 24 DUP(0)
isNewHighScore      DWORD 0

; -------------------- Player & Session State --------------------
playerName          BYTE 24 DUP(0)
rawInputBuf         BYTE 64 DUP(0)

currentLevel        DWORD 1             ; 1 = Grassy, 2 = Desert
difficultyMode      DWORD 0             ; 0 = Normal, 1 = Hard
soundEnabled        DWORD 1             ; 1 = ON, 0 = MUTE
quitToMenuFlag      DWORD 0             ; 1 if player quits mid-race
raceCompletedFlag   DWORD 0             ; 1 if player completed lap 3

playerScore         DWORD 0
playerThrottle      DWORD 1             ; 0 = Slow, 1 = Normal, 2 = Fast
playerShield        DWORD 0             ; 0 or 1 active shield charge
playerGraceTimer    DWORD 0             ; Spawn invulnerability after lap wrap
playerWallCooldown  DWORD 0             ; Cooldown for boundary hit penalty

; Race statistics for Result Screen
coinsCollected      DWORD 0
boostersCollected   DWORD 0
shieldsCollected    DWORD 0
carCollisions       DWORD 0
obstacleHits        DWORD 0
boundaryHits        DWORD 0
totalPenalties      DWORD 0
finishBonusAwarded  DWORD 0

; Race timer variables (frozen accurately during pause)
raceStartMs         DWORD 0
pausedTotalMs       DWORD 0
pauseStartMs        DWORD 0
raceElapsedSec      DWORD 0
lastHudSec          DWORD 0FFFFFFFFh
frameTickCount      DWORD 0

; -------------------- Dynamic Level Configuration --------------------
roadLeft            DWORD L1_LEFT
roadRight           DWORD L1_RIGHT
roadWidth           DWORD L1_WIDTH
activeCoinCount     DWORD L1_COINS
activeObstCount     DWORD L1_OBSTACLES
activeBoostCount    DWORD MAX_BOOSTERS
activeShieldCount   DWORD MAX_SHIELDS
laneChangeEnabled   DWORD 0             ; 0 in Level 1, 1 in Level 2

; Lane divider columns (up to 4 dividers)
laneDivColsL1       DWORD 46, 55, 64, 73
laneDivColsL2       DWORD 50, 56, 63, 69
laneDivActive       DWORD 4 DUP(0)

; Starting X coordinates for the 5 cars
startCarsXL1        DWORD 40, 49, 58, 67, 76
startCarsXL2        DWORD 45, 52, 58, 65, 71

; -------------------- Car Arrays (5 Cars: 0=Player, 1..4=AI) --------------------
carX                DWORD NUM_CARS DUP(0)
carY                DWORD NUM_CARS DUP(0)
carPrevX            DWORD NUM_CARS DUP(0)
carPrevY            DWORD NUM_CARS DUP(0)
carAccum            DWORD NUM_CARS DUP(0)
carLap              DWORD NUM_CARS DUP(0)
carBaseSpeed        DWORD NUM_CARS DUP(0)
carBoostTimer       DWORD NUM_CARS DUP(0)
carSlowTimer        DWORD NUM_CARS DUP(0)
carObstCooldown     DWORD NUM_CARS DUP(0)
carColCooldown      DWORD NUM_CARS DUP(0)
carSteerTimer       DWORD NUM_CARS DUP(0)
carSteerDir         SDWORD NUM_CARS DUP(0)
carFinished         DWORD NUM_CARS DUP(0)
carFinishRank       DWORD NUM_CARS DUP(0)
nextFinishRank      DWORD 1

; Car palette tables (fg + bg*16 for body)
carBodyAttrs        DWORD (white + lightRed * 16), (white + blue * 16), (white + green * 16), (black + yellow * 16), (white + magenta * 16)
carHudAttrs         DWORD (lightRed + black * 16), (lightBlue + black * 16), (lightGreen + black * 16), (yellow + black * 16), (lightMagenta + black * 16)
carTagRed           BYTE "YOU", 0
carTagBlue          BYTE "BLU", 0
carTagGreen         BYTE "GRN", 0
carTagYellow        BYTE "YLW", 0
carTagPurple        BYTE "PRP", 0
carTagPtrs          DWORD OFFSET carTagRed, OFFSET carTagBlue, OFFSET carTagGreen, OFFSET carTagYellow, OFFSET carTagPurple

carFullName0        BYTE "Player (Red)", 0
carFullName1        BYTE "Blue Rival", 0
carFullName2        BYTE "Green Rival", 0
carFullName3        BYTE "Yellow Rival", 0
carFullName4        BYTE "Purple Rival", 0
carFullNamePtrs     DWORD OFFSET carFullName0, OFFSET carFullName1, OFFSET carFullName2, OFFSET carFullName3, OFFSET carFullName4

; Finishing order array (stores car index 0..4 for ranks 1..5)
rankToCarIdx        DWORD NUM_CARS DUP(0)
rankBonusTable      DWORD RANK_BONUS_1, RANK_BONUS_2, RANK_BONUS_3, RANK_BONUS_4, RANK_BONUS_5

; -------------------- Track Item Arrays --------------------
coinX               DWORD MAX_COINS DUP(0)
coinY               DWORD MAX_COINS DUP(0)
coinActive          DWORD MAX_COINS DUP(0)

obstX               DWORD MAX_OBSTACLES DUP(0)
obstY               DWORD MAX_OBSTACLES DUP(0)
obstActive          DWORD MAX_OBSTACLES DUP(0)

boostX              DWORD MAX_BOOSTERS DUP(0)
boostY              DWORD MAX_BOOSTERS DUP(0)
boostActive         DWORD MAX_BOOSTERS DUP(0)

shieldX             DWORD MAX_SHIELDS DUP(0)
shieldY             DWORD MAX_SHIELDS DUP(0)
shieldActive        DWORD MAX_SHIELDS DUP(0)

; -------------------- UI & Text Strings --------------------
strBanner1          BYTE " _____ _   _ ____  ____   ___    ____      _    ____ _____ ____  ", 0
strBanner2          BYTE "|_   _| | | |  _ \| __ ) / _ \  |  _ \    / \  / ___| ____|  _ \ ", 0
strBanner3          BYTE "  | | | | | | |_) |  _ \| | | | | |_) |  / _ \| |   |  _| | |_) |", 0
strBanner4          BYTE "  | | | |_| |  _ <| |_) | |_| | |  _ <  / ___ \ |___| |___|  _ < ", 0
strBanner5          BYTE "  |_|  \___/|_| \_\____/ \___/  |_| \_\/_/   \_\____|_____|_| \_\", 0
strSubtitle         BYTE "COAL Fall 2026 Final Project  |  Measam Raza (23I2636 - AI5A)", 0

strHighScoreLbl     BYTE "HIGHEST RECORD: ", 0
strByLbl            BYTE "  by  ", 0
strPtsLbl           BYTE " pts", 0
strPtsByLbl         BYTE " pts by ", 0
strTimeUnit         BYTE "s", 0

strMenuTitle        BYTE "MAIN MENU", 0
strMenuOpt1         BYTE "[1]  Start New Championship", 0
strMenuOpt2         BYTE "[2]  Instructions & Controls", 0
strMenuOpt3         BYTE "[3]  Quit Game", 0
strMenuOptD         BYTE "[D]  Difficulty : ", 0
strMenuOptM         BYTE "[M]  Sound FX   : ", 0
strDiffNorm         BYTE "NORMAL", 0
strDiffHard         BYTE "HARD  ", 0
strSoundOn          BYTE "ON    ", 0
strSoundMute        BYTE "MUTE  ", 0
strMenuPrompt       BYTE "Press [1], [2], [3], [D], or [M] to choose...", 0

strScoreBoxTitle    BYTE "SCORING & PENALTIES", 0
strScoreLine1       BYTE "Coin Pickup    : +10    Lap Complete   : +50", 0
strScoreLine2       BYTE "Finish 1st-4th : +200 / +150 / +100 / +50", 0
strScoreLine3       BYTE "Car Crash      : -15    Obstacle Hit   : -10", 0
strScoreLine4       BYTE "Boundary Touch : -5     (Score never < 0)", 0

; Instructions Screen Strings
strInstHeader       BYTE "HOW TO PLAY - TURBO RACER X86", 0
strInstCtrlHdr      BYTE "KEYBOARD CONTROLS:", 0
strInstCtrl1        BYTE "A / D  or  Left / Right Arrow : Steer Car Left / Right", 0
strInstCtrl2        BYTE "W / S  or  Up / Down Arrow    : Shift Gear (Slow / Normal / Fast)", 0
strInstCtrl3        BYTE "P                             : Pause / Resume Race", 0
strInstCtrl4        BYTE "M                             : Toggle Sound On / Mute", 0
strInstCtrl5        BYTE "X                             : Quit Current Race to Menu", 0

strInstObjHdr       BYTE "TRACK OBJECTS & POWER-UPS:", 0
strInstObj1         BYTE "Your Red Car  (Avoid collisions & curbs!)", 0
strInstObj2         BYTE "Gold Coin     (+10 points on collection)", 0
strInstObj3         BYTE "Road Barrier  (-10 points & 2s slowdown for all cars)", 0
strInstObj4         BYTE "Speed Booster (+3s speed burst; first car to hit gets it!)", 0
strInstObj5         BYTE "Energy Shield (Bonus: absorbs next car/obstacle crash!)", 0

strInstLvlHdr       BYTE "LEVEL PROGRESSION (3 LAPS PER LEVEL):", 0
strInstLvl1         BYTE "Level 1 (Grassy Park)  : Wide 44-col track, 8 coins, 3 obstacles, straight AI.", 0
strInstLvl2         BYTE "Level 2 (Desert Dunes) : Narrow 32-col road, 14 coins, 6 obstacles, AI weaves lanes!", 0
strInstAnyKey       BYTE "Press any key to return to the Main Menu...", 0

; Name Entry Screen Strings
strNameTitle        BYTE "DRIVER REGISTRATION", 0
strNamePrompt1      BYTE "Enter your racer name (1-16 chars: letters, digits, space, _ or -):", 0
strNamePrompt2      BYTE "Name > ", 0
strNameErr          BYTE "Invalid name! Must be 1-16 chars using A-Z, 0-9, space, _ or -.", 0

; HUD & Race Strings
strHudPlayer        BYTE "RACER:", 0
strHudLvl           BYTE "LVL:", 0
strHudLap           BYTE "LAP:", 0
strHudLapMax        BYTE "/3", 0
strHudScore         BYTE "SCR:", 0
strHudPos           BYTE "POS:", 0
strHudPosMax        BYTE "/5", 0
strHudSpd           BYTE "SPD:", 0
strHudTime          BYTE "TIME:", 0
strHudHi            BYTE "HI:", 0

strSpdSlow          BYTE "SLOW! ", 0
strSpdBoost         BYTE "BOOST!", 0
strSpdGear1         BYTE "GEAR1 ", 0
strSpdGear2         BYTE "NORM  ", 0
strSpdGear3         BYTE "FAST  ", 0
strShieldOn         BYTE "SHIELD", 0
strShieldOff        BYTE "      ", 0

strSubCtrl          BYTE "[A/D]Steer [W/S]Gear [P]Pause [M]Sound [X]Quit", 0
strSubLvl1          BYTE "GRASSY CIRCUIT", 0
strSubLvl2          BYTE "DESERT CANYON ", 0
strSubDiffN         BYTE "DIFF:NORM", 0
strSubDiffH         BYTE "DIFF:HARD", 0
strSubCredit        BYTE "23I2636 Measam Raza", 0
strStandLbl         BYTE "RANK:", 0

; Countdown Strings
strReadyLbl         BYTE "GET READY!", 0
strGoLbl            BYTE " GO!! ", 0

; Pause Overlay Strings
strPauseTitle       BYTE "GAME PAUSED", 0
strPauseInfo        BYTE "Race cars, timers & scoring are frozen.", 0
strPauseOpt1        BYTE "[P] or [1]  Resume Race", 0
strPauseOpt2        BYTE "[2] or [X]  Quit to Main Menu", 0

; Result Screen Strings
strResTitle1        BYTE "LEVEL 1 COMPLETE - CHECKERED FLAG!", 0
strResTitle2        BYTE "CHAMPIONSHIP FINALE - LEVEL 2 COMPLETE!", 0
strResNewHi         BYTE "*** NEW HIGH SCORE RECORD! ***", 0
strResRacer         BYTE "Driver           : ", 0
strResLevel         BYTE "Level Completed  : ", 0
strResPos           BYTE "Final Position   : ", 0
strResScore         BYTE "Final Score      : ", 0
strResCoins         BYTE "Coins Collected  : ", 0
strResBoosts        BYTE "Boosters Grabbed : ", 0
strResShields       BYTE "Shields Picked   : ", 0
strResPenalties     BYTE "Total Penalties  : -", 0
strResColls         BYTE "Car Collisions   : ", 0
strResObsts         BYTE "Obstacle Hits    : ", 0
strResWalls         BYTE "Boundary Hits    : ", 0
strResTime          BYTE "Race Time        : ", 0
strResHi            BYTE "Highest Score    : ", 0

strResStandHdr      BYTE "FINAL FINISHING ORDER:", 0
strResRank1         BYTE "1st", 0
strResRank2         BYTE "2nd", 0
strResRank3         BYTE "3rd", 0
strResRank4         BYTE "4th", 0
strResRank5         BYTE "5th", 0
strResRankPtrs      DWORD OFFSET strResRank1, OFFSET strResRank2, OFFSET strResRank3, OFFSET strResRank4, OFFSET strResRank5
strResOf5           BYTE " of 5  (Bonus +", 0
strResCloseParen    BYTE ")", 0

strResOptNext       BYTE "[1] Next Level (Level 2)    [2] Race Again    [3] Main Menu", 0
strResOptEnd        BYTE "[1] Race Again (Level 1)    [2] Main Menu", 0
strResPressHint     BYTE "Select an option using the number keys...", 0


;                              CODE SEGMENT

.code


; main PROC
; Entry point: initializes console title, cursor, RNG, high score file,
; and runs the main screen state machine.

main PROC
    ; Initialize random seed once
    call Randomize

    ; Set console window title via Win32 SetConsoleTitleA
    push OFFSET consoleTitleStr
    call SetConsoleTitle

    ; Obtain standard output handle for cursor visibility & sizing
    push STD_OUTPUT_HANDLE
    call GetStdHandle
    mov stdOutHandle, eax

    ; Ensure console window/buffer supports at least 120 x 30
    call InitConsole120x30

    ; Hide blinking cursor for clean arcade rendering
    push 0
    call SetCursorVis

    ; Load persisted high score from highscore.txt (falls back to 0 / "None")
    call LoadHighScore

main_menu_loop:
    call ShowStartScreen
    ; EAX returns menu choice: 1 = Start, 2 = Instructions, 3 = Quit
    cmp eax, 1
    je main_start_flow
    cmp eax, 2
    je main_show_inst
    cmp eax, 3
    je main_exit_app
    jmp main_menu_loop

main_show_inst:
    call ShowInstructionsScreen
    jmp main_menu_loop

main_start_flow:
    call ShowNameScreen
    ; Initialize new championship at Level 1 with score 0
    mov currentLevel, 1
    mov playerScore, 0

main_level_loop:
    mov quitToMenuFlag, 0
    mov raceCompletedFlag, 0
    call PlayRaceLevel

    ; If player pressed Quit during race or Pause, return to Start Screen
    cmp quitToMenuFlag, 1
    je main_menu_loop

    ; Level completed -> Show Result Screen
    call ShowResultScreen
    ; EAX returns Result choice: 1 = Next Level (if Lvl 1) or Race Again (if Lvl 2),
    ; 2 = Race Again (if Lvl 1) or Main Menu (if Lvl 2), 3 = Main Menu (if Lvl 1)
    cmp currentLevel, 1
    jne main_res_lvl2

    ; Level 1 Result handling
    cmp eax, 1
    je main_goto_lvl2
    cmp eax, 2
    je main_restart_lvl1
    jmp main_menu_loop

main_goto_lvl2:
    mov currentLevel, 2
    jmp main_level_loop

main_restart_lvl1:
    mov currentLevel, 1
    mov playerScore, 0
    jmp main_level_loop

main_res_lvl2:
    ; Level 2 Result handling
    cmp eax, 1
    je main_restart_lvl1
    jmp main_menu_loop

main_exit_app:
    ; Restore normal cursor and text attributes before exiting
    push 1
    call SetCursorVis
    mov eax, ATTR_DEFAULT
    call SetTextColor
    call Clrscr

    push 0
    call ExitProcess
main ENDP


; InitConsole120x30 PROC
; Ensures console buffer/window is at least 120x30 if started in smaller window.

InitConsole120x30 PROC
    push eax
    push ebx
    push ecx
    push edx

    push OFFSET csbiBuf
    push stdOutHandle
    call GetConsoleScreenBufferInfo
    cmp eax, 0
    je ic120_done

    ; Compute current window width = Right - Left + 1
    movsx eax, csbiBuf.srWindow.Right
    movsx ebx, csbiBuf.srWindow.Left
    sub eax, ebx
    inc eax
    cmp eax, SCREEN_WIDTH
    jl ic120_resize

    ; Compute current window height = Bottom - Top + 1
    movsx eax, csbiBuf.srWindow.Bottom
    movsx ebx, csbiBuf.srWindow.Top
    sub eax, ebx
    inc eax
    cmp eax, SCREEN_HEIGHT
    jge ic120_done

ic120_resize:
    push 001E0078h                      ; COORD {X=120, Y=30}
    push stdOutHandle
    call SetConsoleScreenBufferSize

    push OFFSET consoleWin120x30
    push 1
    push stdOutHandle
    call SetConsoleWindowInfo

ic120_done:
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
InitConsole120x30 ENDP


; SetCursorVis(visibleFlag)
; Stack: [ebp+8] = visibleFlag (0 = hidden, 1 = visible)

SetCursorVis PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    mov eax, [ebp+8]
    mov cursorInfoData.dwSize, 20
    mov cursorInfoData.bVisible, eax

    push OFFSET cursorInfoData
    push stdOutHandle
    call SetConsoleCursorInfo

    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 4
SetCursorVis ENDP


; PlayTone(freqHz, durationMs)
; Stack: [ebp+8] = freqHz, [ebp+12] = durationMs
; Calls Win32 Beep only if soundEnabled == 1.

PlayTone PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    cmp soundEnabled, 1
    jne pt_done

    mov eax, [ebp+8]
    cmp eax, 37
    jl pt_done

    push DWORD PTR [ebp+12]
    push DWORD PTR [ebp+8]
    call Beep

pt_done:
    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 8
PlayTone ENDP


; FlushKeys PROC
; Drains any buffered keyboard events using Irvine32 ReadKeyFlush.

FlushKeys PROC
    push eax
    call ReadKeyFlush
fk_loop:
    call ReadKey
    jnz fk_loop
    pop eax
    ret
FlushKeys ENDP


; SafeGotoxy(col, row)
; Stack: [ebp+8] = col, [ebp+12] = row
; Bounds-checks coordinates to 0..119 and 0..29 before calling Gotoxy.

SafeGotoxy PROC
    push ebp
    mov ebp, esp
    push eax
    push edx

    mov eax, [ebp+8]
    cmp eax, 0
    jge sg_x_ok1
    xor eax, eax
sg_x_ok1:
    cmp eax, SCREEN_WIDTH - 1
    jle sg_x_ok2
    mov eax, SCREEN_WIDTH - 1
sg_x_ok2:
    mov dl, al

    mov eax, [ebp+12]
    cmp eax, 0
    jge sg_y_ok1
    xor eax, eax
sg_y_ok1:
    cmp eax, SCREEN_HEIGHT - 1
    jle sg_y_ok2
    mov eax, SCREEN_HEIGHT - 1
sg_y_ok2:
    mov dh, al

    call Gotoxy

    pop edx
    pop eax
    pop ebp
    ret 8
SafeGotoxy ENDP


; DrawCharAt(col, row, charVal, colorAttr)
; Stack: [ebp+8]=col, [ebp+12]=row, [ebp+16]=charVal, [ebp+20]=colorAttr

DrawCharAt PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    push DWORD PTR [ebp+12]
    push DWORD PTR [ebp+8]
    call SafeGotoxy

    mov eax, [ebp+20]
    call SetTextColor

    mov eax, [ebp+16]
    call WriteChar

    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 16
DrawCharAt ENDP


; DrawRepeatedChar(col, row, charVal, colorAttr, count)
; Stack: [ebp+8]=col, [ebp+12]=row, [ebp+16]=charVal, [ebp+20]=colorAttr, [ebp+24]=count

DrawRepeatedChar PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    mov ecx, [ebp+24]
    cmp ecx, 0
    jle drc_done

    push DWORD PTR [ebp+12]
    push DWORD PTR [ebp+8]
    call SafeGotoxy

    mov eax, [ebp+20]
    call SetTextColor

    mov eax, [ebp+16]
drc_loop:
    call WriteChar
    dec ecx
    jnz drc_loop

drc_done:
    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 20
DrawRepeatedChar ENDP


; DrawStrAt(col, row, pStr, colorAttr)
; Stack: [ebp+8]=col, [ebp+12]=row, [ebp+16]=pStr, [ebp+20]=colorAttr

DrawStrAt PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    push DWORD PTR [ebp+12]
    push DWORD PTR [ebp+8]
    call SafeGotoxy

    mov eax, [ebp+20]
    call SetTextColor

    mov edx, [ebp+16]
    call WriteString

    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 16
DrawStrAt ENDP


; DrawDecAt(col, row, value, colorAttr)
; Stack: [ebp+8]=col, [ebp+12]=row, [ebp+16]=value, [ebp+20]=colorAttr

DrawDecAt PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push edx

    push DWORD PTR [ebp+12]
    push DWORD PTR [ebp+8]
    call SafeGotoxy

    mov eax, [ebp+20]
    call SetTextColor

    mov eax, [ebp+16]
    call WriteDec

    pop edx
    pop ecx
    pop eax
    pop ebp
    ret 16
DrawDecAt ENDP


; DrawBox(x, y, w, h, borderAttr, fillAttr)
; Stack: [ebp+8]=x, [ebp+12]=y, [ebp+16]=w, [ebp+20]=h,
;        [ebp+24]=borderAttr, [ebp+28]=fillAttr
; Draws a double-line CP437 box with interior fill.

DrawBox PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi
    push edi

    mov ebx, [ebp+8]                    ; x
    mov esi, [ebp+12]                   ; y
    mov ecx, [ebp+16]                   ; w
    mov edi, [ebp+20]                   ; h
    cmp ecx, 2
    jl db_done
    cmp edi, 2
    jl db_done

    ; Top border: ╔══...══╗
    push DWORD PTR [ebp+24]
    push CH_DBL_TL
    push esi
    push ebx
    call DrawCharAt

    mov eax, ecx
    sub eax, 2
    mov edx, ebx
    inc edx
    push eax
    push DWORD PTR [ebp+24]
    push CH_DBL_H
    push esi
    push edx
    call DrawRepeatedChar

    mov edx, ebx
    add edx, ecx
    dec edx
    push DWORD PTR [ebp+24]
    push CH_DBL_TR
    push esi
    push edx
    call DrawCharAt

    ; Middle rows
    mov eax, 1                          ; row offset
db_mid_loop:
    mov edx, edi
    dec edx
    cmp eax, edx
    jge db_bot_row

    push eax                            ; save row offset
    add eax, esi                        ; abs row = y + offset

    ; Left ║
    push DWORD PTR [ebp+24]
    push CH_DBL_V
    push eax
    push ebx
    call DrawCharAt

    ; Interior spaces
    mov edx, ecx
    sub edx, 2
    push edx
    push DWORD PTR [ebp+28]
    push ' '
    push eax
    mov edx, ebx
    inc edx
    push edx
    call DrawRepeatedChar

    ; Right ║
    mov edx, ebx
    add edx, ecx
    dec edx
    push DWORD PTR [ebp+24]
    push CH_DBL_V
    push eax
    push edx
    call DrawCharAt

    pop eax
    inc eax
    jmp db_mid_loop

db_bot_row:
    mov eax, esi
    add eax, edi
    dec eax                             ; bottom row = y + h - 1

    push DWORD PTR [ebp+24]
    push CH_DBL_BL
    push eax
    push ebx
    call DrawCharAt

    mov edx, ecx
    sub edx, 2
    push edx
    push DWORD PTR [ebp+24]
    push CH_DBL_H
    push eax
    mov edx, ebx
    inc edx
    push edx
    call DrawRepeatedChar

    mov edx, ebx
    add edx, ecx
    dec edx
    push DWORD PTR [ebp+24]
    push CH_DBL_BR
    push eax
    push edx
    call DrawCharAt

db_done:
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 24
DrawBox ENDP


; GetStrLen(pStr) -> EAX = length
; Stack: [ebp+8]=pStr
; Custom replacement for Irvine32 Str_length.

GetStrLen PROC
    push ebp
    mov ebp, esp
    push esi

    mov esi, [ebp+8]
    xor eax, eax
gsl_loop:
    cmp BYTE PTR [esi+eax], 0
    je gsl_done
    inc eax
    jmp gsl_loop

gsl_done:
    pop esi
    pop ebp
    ret 4
GetStrLen ENDP


; CopyStr(pSrc, pDst, maxLen)
; Stack: [ebp+8]=pSrc, [ebp+12]=pDst, [ebp+16]=maxLen (including null)
; Custom bounded string copy.

CopyStr PROC
    push ebp
    mov ebp, esp
    push eax
    push ecx
    push esi
    push edi

    mov esi, [ebp+8]
    mov edi, [ebp+12]
    mov ecx, [ebp+16]
    cmp ecx, 0
    jle cs_done
    dec ecx                             ; reserve space for null terminator

cs_loop:
    cmp ecx, 0
    je cs_term
    mov al, [esi]
    cmp al, 0
    je cs_term
    mov [edi], al
    inc esi
    inc edi
    dec ecx
    jmp cs_loop

cs_term:
    mov BYTE PTR [edi], 0

cs_done:
    pop edi
    pop esi
    pop ecx
    pop eax
    pop ebp
    ret 12
CopyStr ENDP


; AppendStr(pDst, pSrc, maxTotalLen)
; Stack: [ebp+8]=pDst, [ebp+12]=pSrc, [ebp+16]=maxTotalLen

AppendStr PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push esi
    push edi

    mov edi, [ebp+8]
    mov esi, [ebp+12]
    mov ecx, [ebp+16]

    push edi
    call GetStrLen
    mov ebx, eax                        ; current dst length
    cmp ebx, ecx
    jge aps_done

    add edi, ebx
    sub ecx, ebx
    dec ecx                             ; space left before null

aps_loop:
    cmp ecx, 0
    jle aps_term
    mov al, [esi]
    cmp al, 0
    je aps_term
    mov [edi], al
    inc esi
    inc edi
    dec ecx
    jmp aps_loop

aps_term:
    mov BYTE PTR [edi], 0

aps_done:
    pop edi
    pop esi
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 12
AppendStr ENDP


; UintToStr(value, pBuf)
; Stack: [ebp+8]=value, [ebp+12]=pBuf
; Converts unsigned 32-bit integer to null-terminated ASCII decimal.

UintToStr PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push edi

    mov eax, [ebp+8]
    mov edi, [ebp+12]
    xor ecx, ecx

    cmp eax, 0
    jne uts_div_loop
    mov BYTE PTR [edi], '0'
    mov BYTE PTR [edi+1], 0
    jmp uts_done

uts_div_loop:
    cmp eax, 0
    je uts_pop_loop
    xor edx, edx
    mov ebx, 10
    div ebx
    add dl, '0'
    push edx
    inc ecx
    jmp uts_div_loop

uts_pop_loop:
    cmp ecx, 0
    je uts_term
    pop edx
    mov [edi], dl
    inc edi
    dec ecx
    jmp uts_pop_loop

uts_term:
    mov BYTE PTR [edi], 0

uts_done:
    pop edi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
UintToStr ENDP


; LoadHighScore PROC
; Reads highscore.txt in format "<score>|<name>\r\n".
; Handles missing, empty, or malformed files safely (defaults to 0 / "None").

LoadHighScore PROC
    push eax
    push ebx
    push ecx
    push edx
    push esi
    push edi

    ; Set safe defaults first
    mov highScore, 0
    push 20
    push OFFSET highScoreName
    push OFFSET defaultNoneStr
    call CopyStr

    mov edx, OFFSET scoreFileName
    call OpenInputFile
    cmp eax, INVALID_HANDLE_VALUE
    je lhs_done

    mov ebx, eax                        ; save file handle
    mov edx, OFFSET fileReadBuf
    mov ecx, 120
    call ReadFromFile
    pushfd
    push eax                            ; save bytes read
    mov eax, ebx
    call CloseFile
    pop eax
    popfd
    jc lhs_done                         ; CF=1 -> read error
    cmp eax, 0
    jle lhs_done
    cmp eax, 120
    jle lhs_null_term
    mov eax, 120

lhs_null_term:
    mov esi, OFFSET fileReadBuf
    mov BYTE PTR [esi+eax], 0

    ; Parse digits up to '|'
    xor ecx, ecx                        ; accumulated score
    xor edx, edx                        ; digit count

lhs_digit_loop:
    mov al, [esi]
    cmp al, '|'
    je lhs_found_sep
    cmp al, '0'
    jl lhs_done                         ; malformed
    cmp al, '9'
    jg lhs_done                         ; malformed

    ; Guard against overflow (> 9999999)
    cmp ecx, 999999
    jg lhs_done

    imul ecx, ecx, 10
    movzx eax, al
    sub eax, '0'
    add ecx, eax
    inc edx
    inc esi
    jmp lhs_digit_loop

lhs_found_sep:
    cmp edx, 0
    je lhs_done                         ; no digits before '|'
    inc esi                             ; skip '|'

    ; Copy holder name up to CR/LF/NULL (max 16 chars)
    mov edi, OFFSET highScoreName
    xor edx, edx
lhs_name_loop:
    mov al, [esi]
    cmp al, 0
    je lhs_name_done
    cmp al, 0Dh
    je lhs_name_done
    cmp al, 0Ah
    je lhs_name_done
    cmp al, 20h
    jl lhs_skip_char
    cmp al, 7Eh
    jg lhs_skip_char
    cmp edx, 16
    jge lhs_name_done
    mov [edi], al
    inc edi
    inc edx
lhs_skip_char:
    inc esi
    jmp lhs_name_loop

lhs_name_done:
    mov BYTE PTR [edi], 0
    cmp edx, 0
    jne lhs_commit
    push 20
    push OFFSET highScoreName
    push OFFSET defaultPlayerStr
    call CopyStr

lhs_commit:
    mov highScore, ecx

lhs_done:
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
LoadHighScore ENDP


; SaveHighScore PROC
; Writes "<highScore>|<highScoreName>\r\n" to highscore.txt.

SaveHighScore PROC
    push eax
    push ebx
    push ecx
    push edx
    push edi

    mov fileWriteBuf, 0
    push OFFSET tempNumBuf
    push highScore
    call UintToStr

    push 120
    push OFFSET fileWriteBuf
    push OFFSET tempNumBuf
    call CopyStr

    ; Append "|"
    push OFFSET fileWriteBuf
    call GetStrLen
    mov edi, OFFSET fileWriteBuf
    add edi, eax
    mov BYTE PTR [edi], '|'
    mov BYTE PTR [edi+1], 0

    push 120
    push OFFSET highScoreName
    push OFFSET fileWriteBuf
    call AppendStr

    ; Append CRLF
    push OFFSET fileWriteBuf
    call GetStrLen
    mov edi, OFFSET fileWriteBuf
    add edi, eax
    mov BYTE PTR [edi], 0Dh
    mov BYTE PTR [edi+1], 0Ah
    mov BYTE PTR [edi+2], 0

    mov edx, OFFSET scoreFileName
    call CreateOutputFile
    cmp eax, INVALID_HANDLE_VALUE
    je shs_done

    mov ebx, eax
    push OFFSET fileWriteBuf
    call GetStrLen
    mov ecx, eax
    mov eax, ebx
    mov edx, OFFSET fileWriteBuf
    call WriteToFile

    mov eax, ebx
    call CloseFile

shs_done:
    pop edi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
SaveHighScore ENDP


; CheckAndUpdateHighScore PROC
; Compares playerScore against highScore; updates and saves file if beaten.

CheckAndUpdateHighScore PROC
    push eax
    mov isNewHighScore, 0
    mov eax, playerScore
    cmp eax, highScore
    jle cuhs_done

    mov highScore, eax
    push 20
    push OFFSET highScoreName
    push OFFSET playerName
    call CopyStr
    mov isNewHighScore, 1
    call SaveHighScore

cuhs_done:
    pop eax
    ret
CheckAndUpdateHighScore ENDP


; Sound Effect Helpers

PlaySoundClick PROC
    push 40
    push 780
    call PlayTone
    ret
PlaySoundClick ENDP

PlaySoundError PROC
    push 120
    push 220
    call PlayTone
    ret
PlaySoundError ENDP

PlaySoundCoin PROC
    push 25
    push 1175
    call PlayTone
    ret
PlaySoundCoin ENDP

PlaySoundBoost PROC
    push 25
    push 988
    call PlayTone
    push 30
    push 1319
    call PlayTone
    ret
PlaySoundBoost ENDP

PlaySoundShield PROC
    push 25
    push 784
    call PlayTone
    push 30
    push 1568
    call PlayTone
    ret
PlaySoundShield ENDP

PlaySoundCrash PROC
    push 35
    push 170
    call PlayTone
    ret
PlaySoundCrash ENDP

PlaySoundWall PROC
    push 22
    push 240
    call PlayTone
    ret
PlaySoundWall ENDP

PlaySoundLap PROC
    push 45
    push 659
    call PlayTone
    push 45
    push 784
    call PlayTone
    push 70
    push 1047
    call PlayTone
    ret
PlaySoundLap ENDP

PlaySoundFinish PROC
    push 80
    push 523
    call PlayTone
    push 80
    push 659
    call PlayTone
    push 80
    push 784
    call PlayTone
    push 180
    push 1047
    call PlayTone
    ret
PlaySoundFinish ENDP


; ShowStartScreen PROC -> Returns EAX = 1 (Start), 2 (Instructions), 3 (Quit)

ShowStartScreen PROC
    push ebx
    push ecx
    push edx

    mov eax, ATTR_DEFAULT
    call SetTextColor
    call Clrscr

    ; Outer decorative racing frame (cols 2..117, rows 1..28)
    push ATTR_DEFAULT
    push ATTR_TITLE_CYAN
    push 28
    push 116
    push 1
    push 2
    call DrawBox

    ; Checkered top ribbon inside frame
    mov ebx, 4
sss_chk_loop:
    cmp ebx, 116
    jge sss_chk_done
    mov eax, ebx
    and eax, 1
    cmp eax, 0
    jne sss_chk_b
    push ATTR_FINISH_W
    jmp sss_chk_draw
sss_chk_b:
    push ATTR_FINISH_B
sss_chk_draw:
    push ' '
    push 2
    push ebx
    call DrawCharAt
    inc ebx
    jmp sss_chk_loop
sss_chk_done:

    ; ASCII Title Banner
    push ATTR_TITLE_RED
    push OFFSET strBanner1
    push 3
    push 27
    call DrawStrAt
    push ATTR_TITLE_RED
    push OFFSET strBanner2
    push 4
    push 27
    call DrawStrAt
    push ATTR_TITLE_GOLD
    push OFFSET strBanner3
    push 5
    push 27
    call DrawStrAt
    push ATTR_TITLE_GOLD
    push OFFSET strBanner4
    push 6
    push 27
    call DrawStrAt
    push ATTR_TITLE_CYAN
    push OFFSET strBanner5
    push 7
    push 27
    call DrawStrAt

    push ATTR_TITLE_GREEN
    push OFFSET strSubtitle
    push 9
    push 29
    call DrawStrAt

    ; High Score Box
    push (black + black * 16)
    push (yellow + black * 16)
    push 3
    push 66
    push 11
    push 27
    call DrawBox

    push ATTR_TITLE_GOLD
    push OFFSET strHighScoreLbl
    push 12
    push 31
    call DrawStrAt

    push OFFSET tempNumBuf
    push highScore
    call UintToStr
    push 78
    push OFFSET formatBuf
    push OFFSET tempNumBuf
    call CopyStr
    push 78
    push OFFSET strPtsByLbl
    push OFFSET formatBuf
    call AppendStr
    push 78
    push OFFSET highScoreName
    push OFFSET formatBuf
    call AppendStr

    push ATTR_TITLE_CYAN
    push OFFSET formatBuf
    push 12
    push 47
    call DrawStrAt

    ; Menu Options Box (left)
    push (white + blue * 16)
    push (lightCyan + blue * 16)
    push 9
    push 46
    push 15
    push 10
    call DrawBox

    push (yellow + blue * 16)
    push OFFSET strMenuTitle
    push 15
    push 28
    call DrawStrAt

    push (lightGreen + blue * 16)
    push OFFSET strMenuOpt1
    push 17
    push 14
    call DrawStrAt

    push (white + blue * 16)
    push OFFSET strMenuOpt2
    push 18
    push 14
    call DrawStrAt

    push (lightRed + blue * 16)
    push OFFSET strMenuOpt3
    push 19
    push 14
    call DrawStrAt

    push (yellow + blue * 16)
    push OFFSET strMenuOptD
    push 21
    push 14
    call DrawStrAt

    push (yellow + blue * 16)
    push OFFSET strMenuOptM
    push 22
    push 14
    call DrawStrAt

    ; Scoring Rules Box (right)
    push (white + black * 16)
    push (yellow + black * 16)
    push 9
    push 52
    push 15
    push 58
    call DrawBox

    push ATTR_TITLE_GOLD
    push OFFSET strScoreBoxTitle
    push 15
    push 74
    call DrawStrAt

    push ATTR_TITLE_GREEN
    push OFFSET strScoreLine1
    push 17
    push 61
    call DrawStrAt

    push ATTR_TITLE_CYAN
    push OFFSET strScoreLine2
    push 18
    push 61
    call DrawStrAt

    push ATTR_TITLE_RED
    push OFFSET strScoreLine3
    push 20
    push 61
    call DrawStrAt

    push ATTR_DEFAULT
    push OFFSET strScoreLine4
    push 21
    push 61
    call DrawStrAt

    push ATTR_TITLE_CYAN
    push OFFSET strMenuPrompt
    push 26
    push 36
    call DrawStrAt

    call FlushKeys

sss_refresh_toggles:
    cmp difficultyMode, 0
    jne sss_diff_hard
    push (lightGreen + blue * 16)
    push OFFSET strDiffNorm
    push 21
    push 32
    call DrawStrAt
    jmp sss_draw_sound
sss_diff_hard:
    push (lightRed + blue * 16)
    push OFFSET strDiffHard
    push 21
    push 32
    call DrawStrAt

sss_draw_sound:
    cmp soundEnabled, 1
    jne sss_sound_mute
    push (lightGreen + blue * 16)
    push OFFSET strSoundOn
    push 22
    push 32
    call DrawStrAt
    jmp sss_input_loop
sss_sound_mute:
    push (lightRed + blue * 16)
    push OFFSET strSoundMute
    push 22
    push 32
    call DrawStrAt

sss_input_loop:
    call ReadChar
    cmp al, '1'
    je sss_choose_1
    cmp al, '2'
    je sss_choose_2
    cmp al, '3'
    je sss_choose_3
    cmp al, 'd'
    je sss_toggle_diff
    cmp al, 'D'
    je sss_toggle_diff
    cmp al, 'm'
    je sss_toggle_sound
    cmp al, 'M'
    je sss_toggle_sound
    jmp sss_input_loop

sss_toggle_diff:
    xor difficultyMode, 1
    call PlaySoundClick
    jmp sss_refresh_toggles

sss_toggle_sound:
    xor soundEnabled, 1
    call PlaySoundClick
    jmp sss_refresh_toggles

sss_choose_1:
    call PlaySoundClick
    mov eax, 1
    jmp sss_exit

sss_choose_2:
    call PlaySoundClick
    mov eax, 2
    jmp sss_exit

sss_choose_3:
    call PlaySoundClick
    mov eax, 3

sss_exit:
    pop edx
    pop ecx
    pop ebx
    ret
ShowStartScreen ENDP


; ShowInstructionsScreen PROC
; Displays controls, colored object legend matching in-game sprites, and rules.

ShowInstructionsScreen PROC
    push eax
    push ebx
    push ecx
    push edx

    mov eax, ATTR_DEFAULT
    call SetTextColor
    call Clrscr

    push ATTR_DEFAULT
    push ATTR_TITLE_CYAN
    push 28
    push 114
    push 1
    push 3
    call DrawBox

    push ATTR_TITLE_GOLD
    push OFFSET strInstHeader
    push 2
    push 45
    call DrawStrAt

    ; Controls section
    push ATTR_TITLE_CYAN
    push OFFSET strInstCtrlHdr
    push 4
    push 8
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstCtrl1
    push 5
    push 10
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstCtrl2
    push 6
    push 10
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstCtrl3
    push 7
    push 10
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstCtrl4
    push 8
    push 10
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstCtrl5
    push 9
    push 10
    call DrawStrAt

    ; Track objects legend with actual game sprites
    push ATTR_TITLE_CYAN
    push OFFSET strInstObjHdr
    push 11
    push 8
    call DrawStrAt

    ; Player Car preview at (10, 12..14)
    push (white + lightRed * 16)
    push OFFSET carTagRed
    push 12
    push 10
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strInstObj1
    push 12
    push 16
    call DrawStrAt

    ; Gold Coin ()
    push ATTR_COIN
    push '('
    push 14
    push 10
    call DrawCharAt
    push ATTR_COIN
    push ')'
    push 14
    push 11
    call DrawCharAt
    push ATTR_HUD_BAR
    push OFFSET strInstObj2
    push 14
    push 16
    call DrawStrAt

    ; Obstacle |#|
    push ATTR_OBSTACLE
    push '|'
    push 16
    push 10
    call DrawCharAt
    push ATTR_OBSTACLE
    push '#'
    push 16
    push 11
    call DrawCharAt
    push ATTR_OBSTACLE
    push '|'
    push 16
    push 12
    call DrawCharAt
    push ATTR_HUD_BAR
    push OFFSET strInstObj3
    push 16
    push 16
    call DrawStrAt

    ; Speed Booster >>
    push ATTR_BOOSTER
    push '>'
    push 18
    push 10
    call DrawCharAt
    push ATTR_BOOSTER
    push '>'
    push 18
    push 11
    call DrawCharAt
    push ATTR_HUD_BAR
    push OFFSET strInstObj4
    push 18
    push 16
    call DrawStrAt

    ; Bonus Shield <>
    push ATTR_SHIELD
    push '<'
    push 20
    push 10
    call DrawCharAt
    push ATTR_SHIELD
    push '>'
    push 20
    push 11
    call DrawCharAt
    push ATTR_HUD_BAR
    push OFFSET strInstObj5
    push 20
    push 16
    call DrawStrAt

    ; Levels section
    push ATTR_TITLE_CYAN
    push OFFSET strInstLvlHdr
    push 22
    push 8
    call DrawStrAt
    push ATTR_TITLE_GREEN
    push OFFSET strInstLvl1
    push 23
    push 10
    call DrawStrAt
    push ATTR_TITLE_GOLD
    push OFFSET strInstLvl2
    push 24
    push 10
    call DrawStrAt

    push ATTR_TITLE_CYAN
    push OFFSET strInstAnyKey
    push 27
    push 38
    call DrawStrAt

    call FlushKeys
    call ReadChar
    call PlaySoundClick

    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
ShowInstructionsScreen ENDP


; ValidateAndTrimName(pRaw, pOut) -> EAX = 1 if valid, 0 if invalid
; Stack: [ebp+8]=pRaw, [ebp+12]=pOut
; Rejects empty/whitespace-only names or invalid characters; trims ends to 1..16 chars.

ValidateAndTrimName PROC
    push ebp
    mov ebp, esp
    push ebx
    push ecx
    push edx
    push esi
    push edi

    mov esi, [ebp+8]
    mov edi, [ebp+12]

    ; Skip leading spaces/tabs
vatn_lead:
    mov al, [esi]
    cmp al, ' '
    je vatn_lead_next
    cmp al, 9
    je vatn_lead_next
    jmp vatn_lead_done
vatn_lead_next:
    inc esi
    jmp vatn_lead
vatn_lead_done:

    cmp BYTE PTR [esi], 0
    je vatn_invalid

    ; Find end and trim trailing spaces
    push esi
    call GetStrLen
    mov ecx, eax
    cmp ecx, 0
    je vatn_invalid

vatn_trim_end:
    cmp ecx, 0
    je vatn_invalid
    mov al, [esi+ecx-1]
    cmp al, ' '
    je vatn_trim_dec
    cmp al, 9
    je vatn_trim_dec
    jmp vatn_trim_done
vatn_trim_dec:
    dec ecx
    jmp vatn_trim_end
vatn_trim_done:

    cmp ecx, 0
    jle vatn_invalid
    cmp ecx, 16
    jle vatn_check_chars
    mov ecx, 16                         ; cap validated length at 16 chars

vatn_check_chars:
    xor ebx, ebx
vatn_char_loop:
    cmp ebx, ecx
    jge vatn_copy_out
    mov al, [esi+ebx]

    ; Allow ' ', '_', '-', '0'-'9', 'A'-'Z', 'a'-'z'
    cmp al, ' '
    je vatn_char_ok
    cmp al, '_'
    je vatn_char_ok
    cmp al, '-'
    je vatn_char_ok

    cmp al, '0'
    jl vatn_invalid
    cmp al, '9'
    jle vatn_char_ok

    cmp al, 'A'
    jl vatn_invalid
    cmp al, 'Z'
    jle vatn_char_ok

    cmp al, 'a'
    jl vatn_invalid
    cmp al, 'z'
    jle vatn_char_ok
    jmp vatn_invalid

vatn_char_ok:
    inc ebx
    jmp vatn_char_loop

vatn_copy_out:
    xor ebx, ebx
vatn_copy_loop:
    cmp ebx, ecx
    jge vatn_term
    mov al, [esi+ebx]
    mov [edi+ebx], al
    inc ebx
    jmp vatn_copy_loop
vatn_term:
    mov BYTE PTR [edi+ebx], 0
    mov eax, 1
    jmp vatn_done

vatn_invalid:
    xor eax, eax

vatn_done:
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop ebp
    ret 8
ValidateAndTrimName ENDP


; ShowNameScreen PROC
; Prompts for player name with strict validation & cursor control.

ShowNameScreen PROC
    push eax
    push ebx
    push ecx
    push edx

sns_redraw:
    mov eax, ATTR_DEFAULT
    call SetTextColor
    call Clrscr

    push ATTR_DEFAULT
    push ATTR_TITLE_CYAN
    push 12
    push 78
    push 8
    push 21
    call DrawBox

    push ATTR_TITLE_GOLD
    push OFFSET strNameTitle
    push 9
    push 50
    call DrawStrAt

    push ATTR_HUD_BAR
    push OFFSET strNamePrompt1
    push 12
    push 25
    call DrawStrAt

sns_prompt_only:
    ; Clear input area
    push 25
    push ATTR_DEFAULT
    push ' '
    push 14
    push 46
    call DrawRepeatedChar

    push ATTR_TITLE_CYAN
    push OFFSET strNamePrompt2
    push 14
    push 39
    call DrawStrAt

    ; Show cursor while typing
    push 1
    call SetCursorVis

    call FlushKeys
    mov edx, OFFSET rawInputBuf
    mov ecx, 40
    call ReadString

    push 0
    call SetCursorVis

    push OFFSET playerName
    push OFFSET rawInputBuf
    call ValidateAndTrimName
    cmp eax, 1
    je sns_accepted

    ; Show error message and re-prompt cleanly
    call PlaySoundError
    push ATTR_ERR_TEXT
    push OFFSET strNameErr
    push 17
    push 27
    call DrawStrAt
    jmp sns_prompt_only

sns_accepted:
    call PlaySoundClick
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
ShowNameScreen ENDP


; InitLevelConfig(levelNum)
; Stack: [ebp+8] = levelNum (1 or 2)
; Populates shared level configuration variables and resets cars/items.

InitLevelConfig PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi
    push edi

    mov eax, [ebp+8]
    cmp eax, 2
    je ilc_lvl2

    ; --- Level 1 (Grassy, wide 44-col road) ---
    mov roadLeft, L1_LEFT
    mov roadRight, L1_RIGHT
    mov roadWidth, L1_WIDTH
    mov activeCoinCount, L1_COINS
    mov activeObstCount, L1_OBSTACLES
    mov activeBoostCount, MAX_BOOSTERS
    mov activeShieldCount, MAX_SHIELDS
    mov laneChangeEnabled, 0

    mov esi, OFFSET laneDivColsL1
    mov edi, OFFSET laneDivActive
    mov ecx, 4
ilc_l1_div:
    mov eax, [esi]
    mov [edi], eax
    add esi, 4
    add edi, 4
    dec ecx
    jnz ilc_l1_div

    mov esi, OFFSET startCarsXL1
    jmp ilc_init_cars

ilc_lvl2:
    ; --- Level 2 (Desert, narrow 32-col road) ---
    mov roadLeft, L2_LEFT
    mov roadRight, L2_RIGHT
    mov roadWidth, L2_WIDTH
    mov activeCoinCount, L2_COINS
    mov activeObstCount, L2_OBSTACLES
    mov activeBoostCount, MAX_BOOSTERS
    mov activeShieldCount, MAX_SHIELDS
    mov laneChangeEnabled, 1

    mov esi, OFFSET laneDivColsL2
    mov edi, OFFSET laneDivActive
    mov ecx, 4
ilc_l2_div:
    mov eax, [esi]
    mov [edi], eax
    add esi, 4
    add edi, 4
    dec ecx
    jnz ilc_l2_div

    mov esi, OFFSET startCarsXL2

ilc_init_cars:
    xor ebx, ebx
ilc_car_loop:
    cmp ebx, NUM_CARS
    jge ilc_speeds

    mov eax, [esi+ebx*4]
    mov carX[ebx*4], eax
    mov carPrevX[ebx*4], eax
    mov carY[ebx*4], CAR_START_Y
    mov carPrevY[ebx*4], CAR_START_Y
    mov carAccum[ebx*4], 0
    mov carLap[ebx*4], 0
    mov carBoostTimer[ebx*4], 0
    mov carSlowTimer[ebx*4], 0
    mov carObstCooldown[ebx*4], 0
    mov carColCooldown[ebx*4], 0
    mov carSteerTimer[ebx*4], 10
    mov carSteerDir[ebx*4], 0
    mov carFinished[ebx*4], 0
    mov carFinishRank[ebx*4], 0
    mov rankToCarIdx[ebx*4], 0
    inc ebx
    jmp ilc_car_loop

ilc_speeds:
    ; Player starts at Normal throttle (gear 1 -> speed 8)
    mov playerThrottle, 1
    mov carBaseSpeed[0], 8

    ; Opponent base speeds (slightly varied; faster on Hard difficulty)
    cmp difficultyMode, 1
    je ilc_hard_speeds

    mov carBaseSpeed[4], 7
    mov carBaseSpeed[8], 8
    mov carBaseSpeed[12], 8
    mov carBaseSpeed[16], 9
    jmp ilc_stats_reset

ilc_hard_speeds:
    mov carBaseSpeed[4], 8
    mov carBaseSpeed[8], 9
    mov carBaseSpeed[12], 9
    mov carBaseSpeed[16], 10

ilc_stats_reset:
    mov nextFinishRank, 1
    mov playerShield, 0
    mov playerGraceTimer, 0
    mov playerWallCooldown, 0

    mov coinsCollected, 0
    mov boostersCollected, 0
    mov shieldsCollected, 0
    mov carCollisions, 0
    mov obstacleHits, 0
    mov boundaryHits, 0
    mov totalPenalties, 0
    mov finishBonusAwarded, 0
    mov pausedTotalMs, 0
    mov raceElapsedSec, 0
    mov lastHudSec, 0FFFFFFFFh
    mov frameTickCount, 0

    call SpawnLapItems

    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 4
InitLevelConfig ENDP


; IsItemSpotBusy(x, y, width) -> EAX = 1 if overlaps existing items, 0 if free
; Stack: [ebp+8]=x, [ebp+12]=y, [ebp+16]=width

IsItemSpotBusy PROC
    push ebp
    mov ebp, esp
    push ebx
    push ecx
    push edx
    push esi

    mov ebx, [ebp+8]                    ; candidate x
    mov edx, [ebp+12]                   ; candidate y
    mov esi, [ebp+16]                   ; candidate width

    ; Check active obstacles
    xor ecx, ecx
iisb_obst_loop:
    cmp ecx, activeObstCount
    jge iisb_boost_check
    cmp obstActive[ecx*4], 1
    jne iisb_obst_next
    cmp obstY[ecx*4], edx
    jne iisb_obst_next
    mov eax, obstX[ecx*4]
    add eax, 3                          ; opp right + 1 gap
    cmp ebx, eax
    jg iisb_obst_next
    mov eax, ebx
    add eax, esi
    cmp eax, obstX[ecx*4]
    jl iisb_obst_next
    mov eax, 1
    jmp iisb_done
iisb_obst_next:
    inc ecx
    jmp iisb_obst_loop

iisb_boost_check:
    xor ecx, ecx
iisb_boost_loop:
    cmp ecx, activeBoostCount
    jge iisb_shield_check
    cmp boostActive[ecx*4], 1
    jne iisb_boost_next
    cmp boostY[ecx*4], edx
    jne iisb_boost_next
    mov eax, boostX[ecx*4]
    add eax, 2
    cmp ebx, eax
    jg iisb_boost_next
    mov eax, ebx
    add eax, esi
    cmp eax, boostX[ecx*4]
    jl iisb_boost_next
    mov eax, 1
    jmp iisb_done
iisb_boost_next:
    inc ecx
    jmp iisb_boost_loop

iisb_shield_check:
    xor ecx, ecx
iisb_shield_loop:
    cmp ecx, activeShieldCount
    jge iisb_coin_check
    cmp shieldActive[ecx*4], 1
    jne iisb_shield_next
    cmp shieldY[ecx*4], edx
    jne iisb_shield_next
    mov eax, shieldX[ecx*4]
    add eax, 2
    cmp ebx, eax
    jg iisb_shield_next
    mov eax, ebx
    add eax, esi
    cmp eax, shieldX[ecx*4]
    jl iisb_shield_next
    mov eax, 1
    jmp iisb_done
iisb_shield_next:
    inc ecx
    jmp iisb_shield_loop

iisb_coin_check:
    xor ecx, ecx
iisb_coin_loop:
    cmp ecx, activeCoinCount
    jge iisb_free
    cmp coinActive[ecx*4], 1
    jne iisb_coin_next
    cmp coinY[ecx*4], edx
    jne iisb_coin_next
    mov eax, coinX[ecx*4]
    add eax, 2
    cmp ebx, eax
    jg iisb_coin_next
    mov eax, ebx
    add eax, esi
    cmp eax, coinX[ecx*4]
    jl iisb_coin_next
    mov eax, 1
    jmp iisb_done
iisb_coin_next:
    inc ecx
    jmp iisb_coin_loop

iisb_free:
    xor eax, eax

iisb_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop ebp
    ret 12
IsItemSpotBusy ENDP


; SpawnLapItems PROC
; Spawns random obstacles, boosters, shield, and coins for the current lap.

SpawnLapItems PROC
    push eax
    push ebx
    push ecx
    push edx
    push esi

    ; Deactivate all slots first
    xor ecx, ecx
sli_clear_c:
    cmp ecx, MAX_COINS
    jge sli_clear_o
    mov coinActive[ecx*4], 0
    inc ecx
    jmp sli_clear_c
sli_clear_o:
    xor ecx, ecx
sli_clear_o_loop:
    cmp ecx, MAX_OBSTACLES
    jge sli_clear_b
    mov obstActive[ecx*4], 0
    inc ecx
    jmp sli_clear_o_loop
sli_clear_b:
    xor ecx, ecx
sli_clear_b_loop:
    cmp ecx, MAX_BOOSTERS
    jge sli_clear_s
    mov boostActive[ecx*4], 0
    inc ecx
    jmp sli_clear_b_loop
sli_clear_s:
    mov shieldActive[0], 0

    ; 1. Spawn Obstacles (width 3)
    xor ecx, ecx
sli_obst_loop:
    cmp ecx, activeObstCount
    jge sli_boost_spawn
    mov esi, 25                         ; max retries
sli_obst_try:
    mov eax, roadWidth
    sub eax, 4
    cmp eax, 1
    jge sli_ox_ok
    mov eax, 1
sli_ox_ok:
    call RandomRange
    add eax, roadLeft
    inc eax                             ; keep 1 col away from curb
    mov ebx, eax                        ; x

    mov eax, (ITEM_MAX_Y - ITEM_MIN_Y + 1)
    call RandomRange
    add eax, ITEM_MIN_Y
    mov edx, eax                        ; y

    push 3
    push edx
    push ebx
    call IsItemSpotBusy
    cmp eax, 0
    je sli_obst_place
    dec esi
    jnz sli_obst_try
sli_obst_place:
    mov obstX[ecx*4], ebx
    mov obstY[ecx*4], edx
    mov obstActive[ecx*4], 1
    inc ecx
    jmp sli_obst_loop

    ; 2. Spawn Speed Boosters (width 2)
sli_boost_spawn:
    xor ecx, ecx
sli_boost_loop:
    cmp ecx, activeBoostCount
    jge sli_shield_spawn
    mov esi, 25
sli_boost_try:
    mov eax, roadWidth
    sub eax, 3
    cmp eax, 1
    jge sli_bx_ok
    mov eax, 1
sli_bx_ok:
    call RandomRange
    add eax, roadLeft
    inc eax
    mov ebx, eax

    mov eax, (ITEM_MAX_Y - ITEM_MIN_Y + 1)
    call RandomRange
    add eax, ITEM_MIN_Y
    mov edx, eax

    push 2
    push edx
    push ebx
    call IsItemSpotBusy
    cmp eax, 0
    je sli_boost_place
    dec esi
    jnz sli_boost_try
sli_boost_place:
    mov boostX[ecx*4], ebx
    mov boostY[ecx*4], edx
    mov boostActive[ecx*4], 1
    inc ecx
    jmp sli_boost_loop

    ; 3. Spawn Bonus Shield (width 2)
sli_shield_spawn:
    xor ecx, ecx
sli_shield_loop:
    cmp ecx, activeShieldCount
    jge sli_coin_spawn
    mov esi, 25
sli_shield_try:
    mov eax, roadWidth
    sub eax, 3
    cmp eax, 1
    jge sli_sx_ok
    mov eax, 1
sli_sx_ok:
    call RandomRange
    add eax, roadLeft
    inc eax
    mov ebx, eax

    mov eax, (ITEM_MAX_Y - ITEM_MIN_Y + 1)
    call RandomRange
    add eax, ITEM_MIN_Y
    mov edx, eax

    push 2
    push edx
    push ebx
    call IsItemSpotBusy
    cmp eax, 0
    je sli_shield_place
    dec esi
    jnz sli_shield_try
sli_shield_place:
    mov shieldX[ecx*4], ebx
    mov shieldY[ecx*4], edx
    mov shieldActive[ecx*4], 1
    inc ecx
    jmp sli_shield_loop

    ; 4. Spawn Coins (width 2)
sli_coin_spawn:
    xor ecx, ecx
sli_coin_loop:
    cmp ecx, activeCoinCount
    jge sli_done
    mov esi, 25
sli_coin_try:
    mov eax, roadWidth
    sub eax, 3
    cmp eax, 1
    jge sli_cx_ok
    mov eax, 1
sli_cx_ok:
    call RandomRange
    add eax, roadLeft
    inc eax
    mov ebx, eax

    mov eax, (ITEM_MAX_Y - ITEM_MIN_Y + 1)
    call RandomRange
    add eax, ITEM_MIN_Y
    mov edx, eax

    push 2
    push edx
    push ebx
    call IsItemSpotBusy
    cmp eax, 0
    je sli_coin_place
    dec esi
    jnz sli_coin_try
sli_coin_place:
    mov coinX[ecx*4], ebx
    mov coinY[ecx*4], edx
    mov coinActive[ecx*4], 1
    inc ecx
    jmp sli_coin_loop

sli_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
SpawnLapItems ENDP


; DrawTrackTileAt(col, row)
; Stack: [ebp+8]=col, [ebp+12]=row
; Deterministically renders the static track/scenery cell at (col, row)
; for rows 2..27 so pause/car-erasure restores pixels with zero artifacts.

DrawTrackTileAt PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx

    mov ebx, [ebp+8]                    ; col
    mov ecx, [ebp+12]                   ; row

    ; Check left & right curbs (roadLeft - 1, roadRight + 1)
    mov eax, roadLeft
    dec eax
    cmp ebx, eax
    je dtta_curb
    mov eax, roadRight
    inc eax
    cmp ebx, eax
    je dtta_curb

    ; Inside road [roadLeft .. roadRight]?
    cmp ebx, roadLeft
    jl dtta_scenery
    cmp ebx, roadRight
    jg dtta_scenery

    ; --- Inside Road ---
    cmp ecx, FINISH_LINE_Y
    je dtta_finish_line
    cmp ecx, START_LINE_Y
    je dtta_start_line

    ; Check dashed lane dividers (active on even/spaced rows)
    mov eax, ecx
    and eax, 3
    cmp eax, 1
    je dtta_road_plain

    xor edx, edx
dtta_div_check:
    cmp edx, 4
    jge dtta_road_plain
    cmp ebx, laneDivActive[edx*4]
    je dtta_lane_dash
    inc edx
    jmp dtta_div_check

dtta_lane_dash:
    push ATTR_LANE_DASH
    push CH_V_LINE
    push ecx
    push ebx
    call DrawCharAt
    jmp dtta_done

dtta_road_plain:
    push ATTR_ROAD
    push ' '
    push ecx
    push ebx
    call DrawCharAt
    jmp dtta_done

dtta_finish_line:
    mov eax, ebx
    add eax, ecx
    and eax, 1
    cmp eax, 0
    jne dtta_fin_b
    push ATTR_FINISH_W
    jmp dtta_fin_draw
dtta_fin_b:
    push ATTR_FINISH_B
dtta_fin_draw:
    push ' '
    push ecx
    push ebx
    call DrawCharAt
    jmp dtta_done

dtta_start_line:
    push ATTR_START_LINE
    push '='
    push ecx
    push ebx
    call DrawCharAt
    jmp dtta_done

dtta_curb:
    mov eax, ecx
    shr eax, 1
    and eax, 1
    cmp currentLevel, 2
    je dtta_curb_desert
    cmp eax, 0
    jne dtta_curb_g_b
    push ATTR_CURB_A
    jmp dtta_curb_draw
dtta_curb_g_b:
    push ATTR_CURB_B
    jmp dtta_curb_draw
dtta_curb_desert:
    cmp eax, 0
    jne dtta_curb_d_b
    push ATTR_CURB_D_A
    jmp dtta_curb_draw
dtta_curb_d_b:
    push ATTR_CURB_D_B
dtta_curb_draw:
    push CH_FULL_BLK
    push ecx
    push ebx
    call DrawCharAt
    jmp dtta_done

dtta_scenery:
    ; Choose grassy (Level 1) or desert (Level 2) procedural pattern
    cmp currentLevel, 2
    je dtta_desert_scenery

    ; --- Level 1 Grassy Scenery ---
    ; Tree 1 around (14, 6..8), Tree 2 around (25, 16..18)
    ; Right Tree 3 around (94, 5..7), Tree 4 around (106, 18..20)
    ; Bushes around (8, 22), (100, 12)
    push ecx
    push ebx
    call DrawGrassSceneryCell
    jmp dtta_done

dtta_desert_scenery:
    push ecx
    push ebx
    call DrawDesertSceneryCell

dtta_done:
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
DrawTrackTileAt ENDP


; DrawGrassSceneryCell(col, row)
; Stack: [ebp+8]=col, [ebp+12]=row

DrawGrassSceneryCell PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx

    mov ebx, [ebp+8]                    ; col
    mov ecx, [ebp+12]                   ; row

    ; Tree 1 at (14, 6..8)
    cmp ecx, 6
    jne dgsc_t1_r7
    cmp ebx, 14
    jne dgsc_t2_check
    push ATTR_TREE_TOP
    push '^'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t1_r7:
    cmp ecx, 7
    jne dgsc_t1_r8
    cmp ebx, 13
    jl dgsc_t2_check
    cmp ebx, 15
    jg dgsc_t2_check
    push ATTR_TREE_TOP
    push '*'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t1_r8:
    cmp ecx, 8
    jne dgsc_t2_check
    cmp ebx, 14
    jne dgsc_t2_check
    push ATTR_TREE_TRUNK
    push '#'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done

dgsc_t2_check:
    ; Tree 2 at (25, 16..18)
    cmp ecx, 16
    jne dgsc_t2_r17
    cmp ebx, 25
    jne dgsc_t3_check
    push ATTR_TREE_TOP
    push '^'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t2_r17:
    cmp ecx, 17
    jne dgsc_t2_r18
    cmp ebx, 24
    jl dgsc_t3_check
    cmp ebx, 26
    jg dgsc_t3_check
    push ATTR_TREE_TOP
    push '*'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t2_r18:
    cmp ecx, 18
    jne dgsc_t3_check
    cmp ebx, 25
    jne dgsc_t3_check
    push ATTR_TREE_TRUNK
    push '#'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done

dgsc_t3_check:
    ; Right Tree 3 at (95, 5..7)
    cmp ecx, 5
    jne dgsc_t3_r6
    cmp ebx, 95
    jne dgsc_t4_check
    push ATTR_TREE_TOP
    push '^'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t3_r6:
    cmp ecx, 6
    jne dgsc_t3_r7
    cmp ebx, 94
    jl dgsc_t4_check
    cmp ebx, 96
    jg dgsc_t4_check
    push ATTR_TREE_TOP
    push '*'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t3_r7:
    cmp ecx, 7
    jne dgsc_t4_check
    cmp ebx, 95
    jne dgsc_t4_check
    push ATTR_TREE_TRUNK
    push '#'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done

dgsc_t4_check:
    ; Right Tree 4 at (106, 18..20)
    cmp ecx, 18
    jne dgsc_t4_r19
    cmp ebx, 106
    jne dgsc_bush_check
    push ATTR_TREE_TOP
    push '^'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t4_r19:
    cmp ecx, 19
    jne dgsc_t4_r20
    cmp ebx, 105
    jl dgsc_bush_check
    cmp ebx, 107
    jg dgsc_bush_check
    push ATTR_TREE_TOP
    push '*'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_t4_r20:
    cmp ecx, 20
    jne dgsc_bush_check
    cmp ebx, 106
    jne dgsc_bush_check
    push ATTR_TREE_TRUNK
    push '#'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done

dgsc_bush_check:
    ; Bushes at row 22 cols 7..9 and row 12 cols 100..102
    cmp ecx, 22
    jne dgsc_b2
    cmp ebx, 7
    jl dgsc_grass
    cmp ebx, 9
    jg dgsc_grass
    push ATTR_TREE_TOP
    push '@'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_b2:
    cmp ecx, 12
    jne dgsc_grass
    cmp ebx, 100
    jl dgsc_grass
    cmp ebx, 102
    jg dgsc_grass
    push ATTR_TREE_TOP
    push '@'
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done

dgsc_grass:
    mov eax, ebx
    imul eax, 3
    add eax, ecx
    and eax, 7
    cmp eax, 0
    je dgsc_blade1
    cmp eax, 4
    je dgsc_blade2
    push ATTR_GRASS_B
    push ' '
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_blade1:
    push ATTR_GRASS_A
    push ','
    push ecx
    push ebx
    call DrawCharAt
    jmp dgsc_done
dgsc_blade2:
    push ATTR_GRASS_A
    push '.'
    push ecx
    push ebx
    call DrawCharAt

dgsc_done:
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
DrawGrassSceneryCell ENDP


; DrawDesertSceneryCell(col, row)
; Stack: [ebp+8]=col, [ebp+12]=row

DrawDesertSceneryCell PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx

    mov ebx, [ebp+8]                    ; col
    mov ecx, [ebp+12]                   ; row

    ; Cactus 1 at (18, 8..10)
    cmp ecx, 8
    jne ddsc_c1_r9
    cmp ebx, 18
    jne ddsc_c2_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c1_r9:
    cmp ecx, 9
    jne ddsc_c1_r10
    cmp ebx, 17
    jl ddsc_c2_check
    cmp ebx, 19
    jg ddsc_c2_check
    push ATTR_CACTUS
    push '+'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c1_r10:
    cmp ecx, 10
    jne ddsc_c2_check
    cmp ebx, 18
    jne ddsc_c2_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done

ddsc_c2_check:
    ; Cactus 2 at (97, 14..16)
    cmp ecx, 14
    jne ddsc_c2_r15
    cmp ebx, 97
    jne ddsc_c3_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c2_r15:
    cmp ecx, 15
    jne ddsc_c2_r16
    cmp ebx, 96
    jl ddsc_c3_check
    cmp ebx, 98
    jg ddsc_c3_check
    push ATTR_CACTUS
    push '+'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c2_r16:
    cmp ecx, 16
    jne ddsc_c3_check
    cmp ebx, 97
    jne ddsc_c3_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done

ddsc_c3_check:
    ; Cactus 3 at (10, 20..22)
    cmp ecx, 20
    jne ddsc_c3_r21
    cmp ebx, 10
    jne ddsc_rock_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c3_r21:
    cmp ecx, 21
    jne ddsc_c3_r22
    cmp ebx, 9
    jl ddsc_rock_check
    cmp ebx, 11
    jg ddsc_rock_check
    push ATTR_CACTUS
    push '+'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_c3_r22:
    cmp ecx, 22
    jne ddsc_rock_check
    cmp ebx, 10
    jne ddsc_rock_check
    push ATTR_CACTUS
    push '|'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done

ddsc_rock_check:
    ; Desert rocks at (31, 18..19) and (107, 7..8)
    cmp ecx, 18
    jne ddsc_r2
    cmp ebx, 31
    jl ddsc_sand
    cmp ebx, 32
    jg ddsc_sand
    push ATTR_ROCK
    push 'o'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_r2:
    cmp ecx, 7
    jne ddsc_sand
    cmp ebx, 107
    jl ddsc_sand
    cmp ebx, 109
    jg ddsc_sand
    push ATTR_ROCK
    push 'o'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done

ddsc_sand:
    mov eax, ebx
    imul eax, 5
    add eax, ecx
    and eax, 7
    cmp eax, 1
    je ddsc_dune1
    cmp eax, 5
    je ddsc_dune2
    push ATTR_DESERT_B
    push ' '
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_dune1:
    push ATTR_DESERT_A
    push '.'
    push ecx
    push ebx
    call DrawCharAt
    jmp ddsc_done
ddsc_dune2:
    push ATTR_DESERT_A
    push '~'
    push ecx
    push ebx
    call DrawCharAt

ddsc_done:
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
DrawDesertSceneryCell ENDP


; DrawItem(itemType, index)
; Stack: [ebp+8]=itemType, [ebp+12]=index

DrawItem PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx

    mov eax, [ebp+8]
    mov ecx, [ebp+12]

    cmp eax, ITEM_COIN
    je di_coin
    cmp eax, ITEM_OBSTACLE
    je di_obst
    cmp eax, ITEM_BOOSTER
    je di_boost
    cmp eax, ITEM_SHIELD
    je di_shield
    jmp di_done

di_coin:
    cmp coinActive[ecx*4], 1
    jne di_done
    mov ebx, coinX[ecx*4]
    mov edx, coinY[ecx*4]
    push ATTR_COIN
    push '('
    push edx
    push ebx
    call DrawCharAt
    inc ebx
    push ATTR_COIN
    push ')'
    push edx
    push ebx
    call DrawCharAt
    jmp di_done

di_obst:
    cmp obstActive[ecx*4], 1
    jne di_done
    mov ebx, obstX[ecx*4]
    mov edx, obstY[ecx*4]
    push ATTR_OBSTACLE
    push '|'
    push edx
    push ebx
    call DrawCharAt
    inc ebx
    push ATTR_OBSTACLE
    push '#'
    push edx
    push ebx
    call DrawCharAt
    inc ebx
    push ATTR_OBSTACLE
    push '|'
    push edx
    push ebx
    call DrawCharAt
    jmp di_done

di_boost:
    cmp boostActive[ecx*4], 1
    jne di_done
    mov ebx, boostX[ecx*4]
    mov edx, boostY[ecx*4]
    push ATTR_BOOSTER
    push '>'
    push edx
    push ebx
    call DrawCharAt
    inc ebx
    push ATTR_BOOSTER
    push '>'
    push edx
    push ebx
    call DrawCharAt
    jmp di_done

di_shield:
    cmp shieldActive[ecx*4], 1
    jne di_done
    mov ebx, shieldX[ecx*4]
    mov edx, shieldY[ecx*4]
    push ATTR_SHIELD
    push '<'
    push edx
    push ebx
    call DrawCharAt
    inc ebx
    push ATTR_SHIELD
    push '>'
    push edx
    push ebx
    call DrawCharAt

di_done:
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
DrawItem ENDP


; DrawAllItems PROC

DrawAllItems PROC
    push ecx

    xor ecx, ecx
dai_o:
    cmp ecx, activeObstCount
    jge dai_b_start
    push ecx
    push ITEM_OBSTACLE
    call DrawItem
    inc ecx
    jmp dai_o

dai_b_start:
    xor ecx, ecx
dai_b:
    cmp ecx, activeBoostCount
    jge dai_s_start
    push ecx
    push ITEM_BOOSTER
    call DrawItem
    inc ecx
    jmp dai_b

dai_s_start:
    xor ecx, ecx
dai_s:
    cmp ecx, activeShieldCount
    jge dai_c_start
    push ecx
    push ITEM_SHIELD
    call DrawItem
    inc ecx
    jmp dai_s

dai_c_start:
    xor ecx, ecx
dai_c:
    cmp ecx, activeCoinCount
    jge dai_done
    push ecx
    push ITEM_COIN
    call DrawItem
    inc ecx
    jmp dai_c

dai_done:
    pop ecx
    ret
DrawAllItems ENDP


; RestoreCellWithItems(col, row)
; Stack: [ebp+8]=col, [ebp+12]=row
; Restores underlying track tile at (col, row), then redraws any active item
; that occupies (col, row). Used when cars move off a cell.

RestoreCellWithItems PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx

    mov ebx, [ebp+8]
    mov edx, [ebp+12]

    push edx
    push ebx
    call DrawTrackTileAt

    ; Check active items on row == edx
    xor ecx, ecx
rcwi_c:
    cmp ecx, activeCoinCount
    jge rcwi_b_start
    cmp coinActive[ecx*4], 1
    jne rcwi_c_next
    cmp coinY[ecx*4], edx
    jne rcwi_c_next
    mov eax, coinX[ecx*4]
    cmp ebx, eax
    jl rcwi_c_next
    inc eax
    cmp ebx, eax
    jg rcwi_c_next
    push ecx
    push ITEM_COIN
    call DrawItem
rcwi_c_next:
    inc ecx
    jmp rcwi_c

rcwi_b_start:
    xor ecx, ecx
rcwi_b:
    cmp ecx, activeBoostCount
    jge rcwi_s_start
    cmp boostActive[ecx*4], 1
    jne rcwi_b_next
    cmp boostY[ecx*4], edx
    jne rcwi_b_next
    mov eax, boostX[ecx*4]
    cmp ebx, eax
    jl rcwi_b_next
    inc eax
    cmp ebx, eax
    jg rcwi_b_next
    push ecx
    push ITEM_BOOSTER
    call DrawItem
rcwi_b_next:
    inc ecx
    jmp rcwi_b

rcwi_s_start:
    xor ecx, ecx
rcwi_s:
    cmp ecx, activeShieldCount
    jge rcwi_o_start
    cmp shieldActive[ecx*4], 1
    jne rcwi_s_next
    cmp shieldY[ecx*4], edx
    jne rcwi_s_next
    mov eax, shieldX[ecx*4]
    cmp ebx, eax
    jl rcwi_s_next
    inc eax
    cmp ebx, eax
    jg rcwi_s_next
    push ecx
    push ITEM_SHIELD
    call DrawItem
rcwi_s_next:
    inc ecx
    jmp rcwi_s

rcwi_o_start:
    xor ecx, ecx
rcwi_o:
    cmp ecx, activeObstCount
    jge rcwi_done
    cmp obstActive[ecx*4], 1
    jne rcwi_o_next
    cmp obstY[ecx*4], edx
    jne rcwi_o_next
    mov eax, obstX[ecx*4]
    cmp ebx, eax
    jl rcwi_o_next
    add eax, 2
    cmp ebx, eax
    jg rcwi_o_next
    push ecx
    push ITEM_OBSTACLE
    call DrawItem
rcwi_o_next:
    inc ecx
    jmp rcwi_o

rcwi_done:
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
RestoreCellWithItems ENDP


; EraseCarAtPrev(carIdx)
; Stack: [ebp+8] = carIdx (0..4)
; Restores all 3x3 cells at (carPrevX, carPrevY).

EraseCarAtPrev PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi
    push edi

    mov esi, [ebp+8]
    mov ebx, carPrevX[esi*4]
    mov edx, carPrevY[esi*4]

    xor ecx, ecx
ecp_row_loop:
    cmp ecx, 3
    jge ecp_done
    mov eax, edx
    add eax, ecx
    cmp eax, TRACK_TOP_Y
    jl ecp_row_next
    cmp eax, TRACK_BOT_Y
    jg ecp_row_next

    push eax
    push ebx
    call RestoreCellWithItems

    mov edi, ebx
    inc edi
    push eax
    push edi
    call RestoreCellWithItems

    inc edi
    push eax
    push edi
    call RestoreCellWithItems

ecp_row_next:
    inc ecx
    jmp ecp_row_loop

ecp_done:
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 4
EraseCarAtPrev ENDP


; DrawCar(carIdx)
; Stack: [ebp+8] = carIdx (0..4)
; Draws 3x3 top-down car sprite:
;   o^o
;   |=|
;   o#o

DrawCar PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi

    mov esi, [ebp+8]
    cmp carFinished[esi*4], 1
    je dc_done

    mov ebx, carX[esi*4]
    mov ecx, carY[esi*4]
    mov edx, carBodyAttrs[esi*4]

    ; Row 0 (front nose)
    cmp ecx, TRACK_TOP_Y
    jl dc_row1
    cmp ecx, TRACK_BOT_Y
    jg dc_row1

    push ATTR_CAR_TIRE
    push 'o'
    push ecx
    push ebx
    call DrawCharAt

    mov eax, ebx
    inc eax
    push edx
    push '^'
    push ecx
    push eax
    call DrawCharAt

    inc eax
    push ATTR_CAR_TIRE
    push 'o'
    push ecx
    push eax
    call DrawCharAt

dc_row1:
    inc ecx
    cmp ecx, TRACK_TOP_Y
    jl dc_row2
    cmp ecx, TRACK_BOT_Y
    jg dc_row2

    push edx
    push '|'
    push ecx
    push ebx
    call DrawCharAt

    mov eax, ebx
    inc eax
    ; Highlight Player windshield in bright cyan if Shield active
    cmp esi, 0
    jne dc_r1_norm
    cmp playerShield, 1
    jne dc_r1_norm
    push ATTR_CAR_SHIELD
    jmp dc_r1_mid
dc_r1_norm:
    push edx
dc_r1_mid:
    push '='
    push ecx
    push eax
    call DrawCharAt

    inc eax
    push edx
    push '|'
    push ecx
    push eax
    call DrawCharAt

dc_row2:
    inc ecx
    cmp ecx, TRACK_TOP_Y
    jl dc_done
    cmp ecx, TRACK_BOT_Y
    jg dc_done

    push ATTR_CAR_TIRE
    push 'o'
    push ecx
    push ebx
    call DrawCharAt

    mov eax, ebx
    inc eax
    push edx
    push '#'
    push ecx
    push eax
    call DrawCharAt

    inc eax
    push ATTR_CAR_TIRE
    push 'o'
    push ecx
    push eax
    call DrawCharAt

dc_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 4
DrawCar ENDP


; DrawAllCars PROC

DrawAllCars PROC
    push ecx
    xor ecx, ecx
dac_loop:
    cmp ecx, NUM_CARS
    jge dac_done
    push ecx
    call DrawCar
    inc ecx
    jmp dac_loop
dac_done:
    pop ecx
    ret
DrawAllCars ENDP


; DrawArenaStatic PROC
; Draws static HUD frame, controls bar, full track/scenery, and bottom strip.

DrawArenaStatic PROC
    push eax
    push ebx
    push ecx

    ; Clear HUD bars (rows 0, 1, 28, 29; keep row 29 to 119 chars to avoid scroll)
    push SCREEN_WIDTH
    push ATTR_HUD_BAR
    push ' '
    push 0
    push 0
    call DrawRepeatedChar

    push SCREEN_WIDTH
    push ATTR_HUD_SUB
    push ' '
    push 1
    push 0
    call DrawRepeatedChar

    push SCREEN_WIDTH
    push ATTR_HUD_BAR
    push CH_DBL_H
    push 28
    push 0
    call DrawRepeatedChar

    push SCREEN_WIDTH - 1
    push ATTR_HUD_BAR
    push ' '
    push 29
    push 0
    call DrawRepeatedChar

    ; Static HUD labels on Row 0
    push ATTR_HUD_SUB
    push OFFSET strHudPlayer
    push 0
    push 1
    call DrawStrAt
    push ATTR_TITLE_GOLD
    push OFFSET playerName
    push 0
    push 8
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudLvl
    push 0
    push 26
    call DrawStrAt
    push ATTR_TITLE_CYAN
    push currentLevel
    push 0
    push 30
    call DrawDecAt

    push ATTR_HUD_SUB
    push OFFSET strHudLap
    push 0
    push 33
    call DrawStrAt
    push ATTR_TITLE_GREEN
    push OFFSET strHudLapMax
    push 0
    push 38
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudScore
    push 0
    push 43
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudPos
    push 0
    push 55
    call DrawStrAt
    push ATTR_HUD_BAR
    push OFFSET strHudPosMax
    push 0
    push 60
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudSpd
    push 0
    push 65
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudTime
    push 0
    push 85
    call DrawStrAt

    push ATTR_HUD_SUB
    push OFFSET strHudHi
    push 0
    push 98
    call DrawStrAt
    push ATTR_TITLE_CYAN
    push highScore
    push 0
    push 101
    call DrawDecAt

    ; Row 1 controls & level badge
    push ATTR_HUD_SUB
    push OFFSET strSubCtrl
    push 1
    push 1
    call DrawStrAt

    cmp currentLevel, 1
    jne das_sub_l2
    push ATTR_TITLE_GREEN
    push OFFSET strSubLvl1
    push 1
    push 52
    call DrawStrAt
    jmp das_sub_diff
das_sub_l2:
    push ATTR_TITLE_GOLD
    push OFFSET strSubLvl2
    push 1
    push 52
    call DrawStrAt

das_sub_diff:
    cmp difficultyMode, 0
    jne das_sub_h
    push ATTR_TITLE_CYAN
    push OFFSET strSubDiffN
    push 1
    push 69
    call DrawStrAt
    jmp das_sub_snd
das_sub_h:
    push ATTR_TITLE_RED
    push OFFSET strSubDiffH
    push 1
    push 69
    call DrawStrAt

das_sub_snd:
    call DrawSoundHudBadge

    ; Rows 2..27: Track & Scenery
    mov ecx, FINISH_LINE_Y
das_row_loop:
    cmp ecx, START_LINE_Y
    jg das_bottom_bar
    xor ebx, ebx
das_col_loop:
    cmp ebx, SCREEN_WIDTH
    jge das_next_row
    push ecx
    push ebx
    call DrawTrackTileAt
    inc ebx
    jmp das_col_loop
das_next_row:
    inc ecx
    jmp das_row_loop

das_bottom_bar:
    push ATTR_HUD_SUB
    push OFFSET strStandLbl
    push 29
    push 1
    call DrawStrAt
    push ATTR_HUD_SUB
    push OFFSET strSubCredit
    push 29
    push 99
    call DrawStrAt

    pop ecx
    pop ebx
    pop eax
    ret
DrawArenaStatic ENDP


; DrawSoundHudBadge PROC
; Updates the sound status indicator on Row 1.

DrawSoundHudBadge PROC
    cmp soundEnabled, 1
    jne dshb_mute
    push (lightGreen + black * 16)
    push OFFSET strSoundOn
    push 1
    push 82
    call DrawStrAt
    ret
dshb_mute:
    push (lightRed + black * 16)
    push OFFSET strSoundMute
    push 1
    push 82
    call DrawStrAt
    ret
DrawSoundHudBadge ENDP


; ComputePlayerPosition -> EAX = rank 1..5
; Ranks Player against all 5 cars based on finished rank, laps, and Y position.

ComputePlayerPosition PROC
    push ebx
    push ecx
    push edx
    push esi

    cmp carFinished[0], 1
    jne cpp_active
    mov eax, carFinishRank[0]
    jmp cpp_done

cpp_active:
    ; Player progress = carLap[0]*100 + (CAR_START_Y - carY[0])
    mov ebx, carLap[0]
    imul ebx, ebx, 100
    mov eax, CAR_START_Y
    sub eax, carY[0]
    add ebx, eax

    mov eax, 1                          ; rank starts at 1
    mov ecx, 1
cpp_loop:
    cmp ecx, NUM_CARS
    jge cpp_done
    cmp carFinished[ecx*4], 1
    je cpp_ahead

    mov edx, carLap[ecx*4]
    imul edx, edx, 100
    mov esi, CAR_START_Y
    sub esi, carY[ecx*4]
    add edx, esi

    cmp edx, ebx
    jle cpp_next
cpp_ahead:
    inc eax
cpp_next:
    inc ecx
    jmp cpp_loop

cpp_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    ret
ComputePlayerPosition ENDP


; UpdateLiveStandings PROC
; Updates live 1st..5th order display on Row 29.

UpdateLiveStandings PROC
    push eax
    push ebx
    push ecx
    push edx
    push esi
    push edi

    sub esp, 40                         ; local arrays: [esp+0..16]=idx, [esp+20..36]=metric
    mov ecx, 0
uls_build:
    cmp ecx, NUM_CARS
    jge uls_sort_outer
    mov [esp+ecx*4], ecx
    cmp carFinished[ecx*4], 1
    jne uls_not_fin
    ; Finished cars always outrank active cars: 1000 - finishRank
    mov eax, 1000
    sub eax, carFinishRank[ecx*4]
    mov [esp+20+ecx*4], eax
    jmp uls_build_next
uls_not_fin:
    mov eax, carLap[ecx*4]
    imul eax, eax, 100
    mov edx, CAR_START_Y
    sub edx, carY[ecx*4]
    add eax, edx
    mov [esp+20+ecx*4], eax
uls_build_next:
    inc ecx
    jmp uls_build

uls_sort_outer:
    xor ecx, ecx
uls_outer_loop:
    cmp ecx, NUM_CARS - 1
    jge uls_draw
    mov ebx, ecx
    inc ebx
uls_inner_loop:
    cmp ebx, NUM_CARS
    jge uls_outer_next
    mov eax, [esp+20+ecx*4]
    cmp eax, [esp+20+ebx*4]
    jge uls_inner_next
    ; Swap metrics and indices
    mov edx, [esp+20+ebx*4]
    mov [esp+20+ecx*4], edx
    mov [esp+20+ebx*4], eax

    mov eax, [esp+ecx*4]
    mov edx, [esp+ebx*4]
    mov [esp+ecx*4], edx
    mov [esp+ebx*4], eax
uls_inner_next:
    inc ebx
    jmp uls_inner_loop
uls_outer_next:
    inc ecx
    jmp uls_outer_loop

uls_draw:
    xor ecx, ecx
    mov edi, 8                          ; starting column on row 29
uls_draw_loop:
    cmp ecx, NUM_CARS
    jge uls_cleanup
    mov eax, ecx
    inc eax
    push ATTR_HUD_SUB
    push eax
    push 29
    push edi
    call DrawDecAt

    push ATTR_HUD_SUB
    push ':'
    push 29
    mov eax, edi
    inc eax
    push eax
    call DrawCharAt

    mov esi, [esp+ecx*4]
    push carHudAttrs[esi*4]
    push carTagPtrs[esi*4]
    push 29
    mov eax, edi
    add eax, 2
    push eax
    call DrawStrAt

    add edi, 8
    inc ecx
    jmp uls_draw_loop

uls_cleanup:
    add esp, 40
    pop edi
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
UpdateLiveStandings ENDP


; UpdateHud PROC
; Refreshes dynamic HUD values on Row 0 and Row 29 without flickering.

UpdateHud PROC
    push eax
    push ebx
    push ecx
    push edx

    ; Lap
    push ATTR_TITLE_GREEN
    push carLap[0]
    push 0
    push 37
    call DrawDecAt

    ; Score (pad spaces to erase leftover digits when score drops)
    push 6
    push ATTR_HUD_BAR
    push ' '
    push 0
    push 47
    call DrawRepeatedChar

    push ATTR_TITLE_GOLD
    push playerScore
    push 0
    push 47
    call DrawDecAt

    ; Position
    call ComputePlayerPosition
    push ATTR_HUD_BAR
    push eax
    push 0
    push 59
    call DrawDecAt

    ; Speed / status indicator
    cmp carSlowTimer[0], 0
    jle uh_check_boost
    push (lightRed + black * 16)
    push OFFSET strSpdSlow
    push 0
    push 69
    call DrawStrAt
    jmp uh_shield

uh_check_boost:
    cmp carBoostTimer[0], 0
    jle uh_check_gear
    push (lightCyan + black * 16)
    push OFFSET strSpdBoost
    push 0
    push 69
    call DrawStrAt
    jmp uh_shield

uh_check_gear:
    cmp playerThrottle, 0
    jne uh_g2
    push ATTR_HUD_SUB
    push OFFSET strSpdGear1
    push 0
    push 69
    call DrawStrAt
    jmp uh_shield
uh_g2:
    cmp playerThrottle, 1
    jne uh_g3
    push ATTR_TITLE_GREEN
    push OFFSET strSpdGear2
    push 0
    push 69
    call DrawStrAt
    jmp uh_shield
uh_g3:
    push ATTR_TITLE_GOLD
    push OFFSET strSpdGear3
    push 0
    push 69
    call DrawStrAt

uh_shield:
    cmp playerShield, 1
    jne uh_sh_off
    push (lightCyan + black * 16)
    push OFFSET strShieldOn
    push 0
    push 76
    call DrawStrAt
    jmp uh_time
uh_sh_off:
    push ATTR_HUD_BAR
    push OFFSET strShieldOff
    push 0
    push 76
    call DrawStrAt

uh_time:
    call GetMseconds
    sub eax, raceStartMs
    sub eax, pausedTotalMs
    cmp eax, 0
    jge uh_div_sec
    xor eax, eax
uh_div_sec:
    xor edx, edx
    mov ebx, 1000
    div ebx
    mov raceElapsedSec, eax
    cmp eax, lastHudSec
    je uh_standings
    mov lastHudSec, eax

    ; Format MM:SS at (90, 0)
    xor edx, edx
    mov ebx, 60
    div ebx                             ; EAX = mins, EDX = secs
    mov ecx, edx

    push ATTR_HUD_BAR
    push '0'
    push 0
    push 90
    call DrawCharAt
    cmp eax, 10
    jl uh_min_1dig
    push ATTR_HUD_BAR
    push eax
    push 0
    push 90
    call DrawDecAt
    jmp uh_colon
uh_min_1dig:
    push ATTR_HUD_BAR
    push eax
    push 0
    push 91
    call DrawDecAt

uh_colon:
    push ATTR_HUD_BAR
    push ':'
    push 0
    push 92
    call DrawCharAt

    push ATTR_HUD_BAR
    push '0'
    push 0
    push 93
    call DrawCharAt
    cmp ecx, 10
    jl uh_sec_1dig
    push ATTR_HUD_BAR
    push ecx
    push 0
    push 93
    call DrawDecAt
    jmp uh_standings
uh_sec_1dig:
    push ATTR_HUD_BAR
    push ecx
    push 0
    push 94
    call DrawDecAt

uh_standings:
    call UpdateLiveStandings

    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
UpdateHud ENDP


; RunCountdown PROC
; Displays 3 -> 2 -> 1 -> GO! inside a clean road box before race start.

RunCountdown PROC
    push eax
    push ebx
    push ecx

    mov ebx, roadLeft
    add ebx, roadRight
    shr ebx, 1
    sub ebx, 7                          ; centered box X (width 14)

    push (white + blue * 16)
    push (yellow + blue * 16)
    push 5
    push 14
    push 11
    push ebx
    call DrawBox

    mov eax, ebx
    add eax, 2
    push (yellow + blue * 16)
    push OFFSET strReadyLbl
    push 12
    push eax
    call DrawStrAt

    mov ecx, 3
rc_loop:
    push (lightCyan + blue * 16)
    push ecx
    push 14
    mov eax, ebx
    add eax, 6
    push eax
    call DrawDecAt

    cmp ecx, 3
    je rc_t3
    cmp ecx, 2
    je rc_t2
    push 120
    push 659
    call PlayTone
    jmp rc_wait
rc_t3:
    push 120
    push 523
    call PlayTone
    jmp rc_wait
rc_t2:
    push 120
    push 587
    call PlayTone
rc_wait:
    mov eax, 880
    call Delay
    dec ecx
    jnz rc_loop

    ; GO!!
    push (lightGreen + blue * 16)
    push OFFSET strGoLbl
    push 14
    mov eax, ebx
    add eax, 4
    push eax
    call DrawStrAt

    push 220
    push 880
    call PlayTone
    mov eax, 300
    call Delay

    ; Cleanly restore track tiles & items behind the countdown box
    mov ecx, 11
rc_clear_y:
    cmp ecx, 16
    jge rc_redraw_items
    mov eax, ebx
rc_clear_x:
    mov edx, ebx
    add edx, 14
    cmp eax, edx
    jge rc_next_y
    push ecx
    push eax
    call RestoreCellWithItems
    inc eax
    jmp rc_clear_x
rc_next_y:
    inc ecx
    jmp rc_clear_y

rc_redraw_items:
    call DrawAllCars
    call FlushKeys

    pop ecx
    pop ebx
    pop eax
    ret
RunCountdown ENDP


; AddScore(signedDelta)
; Stack: [ebp+8] = signedDelta
; Adds delta to playerScore and clamps at 0.

AddScore PROC
    push ebp
    mov ebp, esp
    push eax

    mov eax, playerScore
    add eax, [ebp+8]
    cmp eax, 0
    jge as_store
    xor eax, eax
as_store:
    mov playerScore, eax

    pop eax
    pop ebp
    ret 4
AddScore ENDP


; ApplySlowdown(carIdx)
; Stack: [ebp+8] = carIdx
; Sets 2s slowdown timer for carIdx.

ApplySlowdown PROC
    push ebp
    mov ebp, esp
    push esi

    mov esi, [ebp+8]
    mov carSlowTimer[esi*4], SLOW_TICKS

    pop esi
    pop ebp
    ret 4
ApplySlowdown ENDP


; ApplyBoost(carIdx)
; Stack: [ebp+8] = carIdx
; If carIdx is slowed, restores normal speed; otherwise grants 3s speed boost.

ApplyBoost PROC
    push ebp
    mov ebp, esp
    push esi

    mov esi, [ebp+8]
    cmp carSlowTimer[esi*4], 0
    jle ab_full
    mov carSlowTimer[esi*4], 0
    mov carBoostTimer[esi*4], 0
    jmp ab_done
ab_full:
    mov carBoostTimer[esi*4], BOOST_TICKS

ab_done:
    pop esi
    pop ebp
    ret 4
ApplyBoost ENDP


; WillCarOverlapAny(carIdx, testX, testY) -> EAX = 1 if collision, 0 if clear
; Stack: [ebp+8]=carIdx, [ebp+12]=testX, [ebp+16]=testY

WillCarOverlapAny PROC
    push ebp
    mov ebp, esp
    push ebx
    push ecx
    push edx
    push esi

    mov esi, [ebp+8]
    mov ebx, [ebp+12]
    mov edx, [ebp+16]

    xor ecx, ecx
wcoa_loop:
    cmp ecx, NUM_CARS
    jge wcoa_clear
    cmp ecx, esi
    je wcoa_next
    cmp carFinished[ecx*4], 1
    je wcoa_next

    ; |testX - carX[ecx]| <= 2 && |testY - carY[ecx]| <= 2
    mov eax, ebx
    sub eax, carX[ecx*4]
    cmp eax, 0
    jge wcoa_abs_x
    neg eax
wcoa_abs_x:
    cmp eax, 2
    jg wcoa_next

    mov eax, edx
    sub eax, carY[ecx*4]
    cmp eax, 0
    jge wcoa_abs_y
    neg eax
wcoa_abs_y:
    cmp eax, 2
    jg wcoa_next

    mov eax, 1
    jmp wcoa_done

wcoa_next:
    inc ecx
    jmp wcoa_loop

wcoa_clear:
    xor eax, eax

wcoa_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop ebp
    ret 12
WillCarOverlapAny ENDP


; HandlePlayerInput(asciiChar, scanCode)
; Stack: [ebp+8]=asciiChar, [ebp+12]=scanCode
; Handles steering (A/D/Arrows), gear throttle (W/S/Arrows), Sound (M).

HandlePlayerInput PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx

    mov eax, [ebp+8]                    ; ascii
    mov ebx, [ebp+12]                   ; scan code

    ; Check Left (A, a, Left arrow)
    cmp al, 'a'
    je hpi_left
    cmp al, 'A'
    je hpi_left
    cmp al, 0
    jne hpi_chk_right
    cmp bl, SCAN_LEFT
    je hpi_left

hpi_chk_right:
    cmp al, 'd'
    je hpi_right
    cmp al, 'D'
    je hpi_right
    cmp al, 0
    jne hpi_chk_up
    cmp bl, SCAN_RIGHT
    je hpi_right

hpi_chk_up:
    cmp al, 'w'
    je hpi_up
    cmp al, 'W'
    je hpi_up
    cmp al, 0
    jne hpi_chk_down
    cmp bl, SCAN_UP
    je hpi_up

hpi_chk_down:
    cmp al, 's'
    je hpi_down
    cmp al, 'S'
    je hpi_down
    cmp al, 0
    jne hpi_chk_mute
    cmp bl, SCAN_DOWN
    je hpi_down

hpi_chk_mute:
    cmp al, 'm'
    je hpi_mute
    cmp al, 'M'
    je hpi_mute
    jmp hpi_done

hpi_mute:
    xor soundEnabled, 1
    call DrawSoundHudBadge
    call PlaySoundClick
    jmp hpi_done

hpi_left:
    mov ecx, carX[0]
    cmp ecx, roadLeft
    jle hpi_hit_wall
    dec carX[0]
    jmp hpi_done

hpi_right:
    mov ecx, carX[0]
    add ecx, 2
    cmp ecx, roadRight
    jge hpi_hit_wall
    inc carX[0]
    jmp hpi_done

hpi_hit_wall:
    cmp playerWallCooldown, 0
    jne hpi_done
    mov playerWallCooldown, WALL_COOLDOWN_TICKS
    inc boundaryHits
    add totalPenalties, 5
    push PENALTY_BOUNDARY
    call AddScore
    push 0
    call ApplySlowdown
    call PlaySoundWall
    jmp hpi_done

hpi_up:
    cmp playerThrottle, 2
    jge hpi_done
    inc playerThrottle
    jmp hpi_apply_gear

hpi_down:
    cmp playerThrottle, 0
    jle hpi_done
    dec playerThrottle

hpi_apply_gear:
    cmp playerThrottle, 0
    jne hpi_g1
    mov carBaseSpeed[0], 6
    jmp hpi_done
hpi_g1:
    cmp playerThrottle, 1
    jne hpi_g2
    mov carBaseSpeed[0], 8
    jmp hpi_done
hpi_g2:
    mov carBaseSpeed[0], 10

hpi_done:
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 8
HandlePlayerInput ENDP


; CheckCarItemCollisions(carIdx)
; Stack: [ebp+8] = carIdx (0..4)
; Checks coins (player only), speed boosters (all cars), shields (player only),
; and obstacles (all cars).

CheckCarItemCollisions PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi

    mov esi, [ebp+8]
    cmp carFinished[esi*4], 1
    je ccic_done

    mov ebx, carX[esi*4]
    mov edx, carY[esi*4]

    ; 1. Speed Boosters (all 5 cars compete for them)
    xor ecx, ecx
ccic_boost_loop:
    cmp ecx, activeBoostCount
    jge ccic_obst_start
    cmp boostActive[ecx*4], 1
    jne ccic_boost_next

    ; X overlap: ebx <= boostX+1 && ebx+2 >= boostX
    mov eax, boostX[ecx*4]
    inc eax
    cmp ebx, eax
    jg ccic_boost_next
    mov eax, ebx
    add eax, 2
    cmp eax, boostX[ecx*4]
    jl ccic_boost_next

    ; Y overlap: edx <= boostY && edx+2 >= boostY
    mov eax, boostY[ecx*4]
    cmp edx, eax
    jg ccic_boost_next
    mov eax, edx
    add eax, 2
    cmp eax, boostY[ecx*4]
    jl ccic_boost_next

    ; Picked up by car esi!
    mov boostActive[ecx*4], 0
    push boostY[ecx*4]
    push boostX[ecx*4]
    call RestoreCellWithItems
    mov eax, boostX[ecx*4]
    inc eax
    push boostY[ecx*4]
    push eax
    call RestoreCellWithItems

    push esi
    call ApplyBoost
    cmp esi, 0
    jne ccic_obst_start
    inc boostersCollected
    call PlaySoundBoost
    jmp ccic_obst_start

ccic_boost_next:
    inc ecx
    jmp ccic_boost_loop

    ; 2. Obstacles (all 5 cars affected)
ccic_obst_start:
    cmp carObstCooldown[esi*4], 0
    jg ccic_player_only
    xor ecx, ecx
ccic_obst_loop:
    cmp ecx, activeObstCount
    jge ccic_player_only
    cmp obstActive[ecx*4], 1
    jne ccic_obst_next

    mov eax, obstX[ecx*4]
    add eax, 2
    cmp ebx, eax
    jg ccic_obst_next
    mov eax, ebx
    add eax, 2
    cmp eax, obstX[ecx*4]
    jl ccic_obst_next

    mov eax, obstY[ecx*4]
    cmp edx, eax
    jg ccic_obst_next
    mov eax, edx
    add eax, 2
    cmp eax, obstY[ecx*4]
    jl ccic_obst_next

    ; Hit obstacle!
    mov carObstCooldown[esi*4], COL_COOLDOWN_TICKS
    cmp esi, 0
    jne ccic_ai_obst
    cmp playerGraceTimer, 0
    jg ccic_player_only
    cmp playerShield, 1
    jne ccic_p_obst_pen
    mov playerShield, 0
    call PlaySoundShield
    jmp ccic_player_only

ccic_p_obst_pen:
    inc obstacleHits
    add totalPenalties, 10
    push PENALTY_OBSTACLE
    call AddScore
    push 0
    call ApplySlowdown
    call PlaySoundCrash
    jmp ccic_player_only

ccic_ai_obst:
    push esi
    call ApplySlowdown
    jmp ccic_done

ccic_obst_next:
    inc ecx
    jmp ccic_obst_loop

    ; 3. Player-only collectibles (Coins & Bonus Shield)
ccic_player_only:
    cmp esi, 0
    jne ccic_done

    xor ecx, ecx
ccic_coin_loop:
    cmp ecx, activeCoinCount
    jge ccic_shield_start
    cmp coinActive[ecx*4], 1
    jne ccic_coin_next

    mov eax, coinX[ecx*4]
    inc eax
    cmp ebx, eax
    jg ccic_coin_next
    mov eax, ebx
    add eax, 2
    cmp eax, coinX[ecx*4]
    jl ccic_coin_next

    mov eax, coinY[ecx*4]
    cmp edx, eax
    jg ccic_coin_next
    mov eax, edx
    add eax, 2
    cmp eax, coinY[ecx*4]
    jl ccic_coin_next

    ; Collect coin!
    mov coinActive[ecx*4], 0
    push coinY[ecx*4]
    push coinX[ecx*4]
    call RestoreCellWithItems
    mov eax, coinX[ecx*4]
    inc eax
    push coinY[ecx*4]
    push eax
    call RestoreCellWithItems

    inc coinsCollected
    push SCORE_COIN
    call AddScore
    call PlaySoundCoin

ccic_coin_next:
    inc ecx
    jmp ccic_coin_loop

ccic_shield_start:
    xor ecx, ecx
ccic_shield_loop:
    cmp ecx, activeShieldCount
    jge ccic_done
    cmp shieldActive[ecx*4], 1
    jne ccic_shield_next

    mov eax, shieldX[ecx*4]
    inc eax
    cmp ebx, eax
    jg ccic_shield_next
    mov eax, ebx
    add eax, 2
    cmp eax, shieldX[ecx*4]
    jl ccic_shield_next

    mov eax, shieldY[ecx*4]
    cmp edx, eax
    jg ccic_shield_next
    mov eax, edx
    add eax, 2
    cmp eax, shieldY[ecx*4]
    jl ccic_shield_next

    mov shieldActive[ecx*4], 0
    push shieldY[ecx*4]
    push shieldX[ecx*4]
    call RestoreCellWithItems
    mov eax, shieldX[ecx*4]
    inc eax
    push shieldY[ecx*4]
    push eax
    call RestoreCellWithItems

    mov playerShield, 1
    inc shieldsCollected
    call PlaySoundShield

ccic_shield_next:
    inc ecx
    jmp ccic_shield_loop

ccic_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 4
CheckCarItemCollisions ENDP


; CheckPlayerOpponentCollisions PROC
; Checks Player (index 0) against all active opponents (1..4).
; Applies penalty, separation nudge, and slowdown (or absorbs with shield).

CheckPlayerOpponentCollisions PROC
    push eax
    push ebx
    push ecx
    push edx
    push esi

    cmp carFinished[0], 1
    je cpoc_done

    mov ecx, 1
cpoc_loop:
    cmp ecx, NUM_CARS
    jge cpoc_done
    cmp carFinished[ecx*4], 1
    je cpoc_next
    cmp carColCooldown[ecx*4], 0
    jg cpoc_next

    ; 3x3 overlap: |x0 - xc| <= 2 && |y0 - yc| <= 2
    mov eax, carX[0]
    sub eax, carX[ecx*4]
    cmp eax, 0
    jge cpoc_ax
    neg eax
cpoc_ax:
    cmp eax, 2
    jg cpoc_next

    mov eax, carY[0]
    sub eax, carY[ecx*4]
    cmp eax, 0
    jge cpoc_ay
    neg eax
cpoc_ay:
    cmp eax, 2
    jg cpoc_next

    ; Collision detected with opponent ecx
    mov carColCooldown[ecx*4], COL_COOLDOWN_TICKS

    ; Separate cars safely
    mov ebx, carX[0]
    cmp ebx, carX[ecx*4]
    jl cpoc_nudge_left
    mov edx, ebx
    add edx, 3
    cmp edx, roadRight
    jg cpoc_nudge_down
    inc carX[0]
    jmp cpoc_penalty
cpoc_nudge_left:
    cmp ebx, roadLeft
    jle cpoc_nudge_down
    dec carX[0]
    jmp cpoc_penalty
cpoc_nudge_down:
    cmp carY[0], CAR_START_Y
    jge cpoc_penalty
    inc carY[0]

cpoc_penalty:
    cmp playerGraceTimer, 0
    jg cpoc_next
    cmp playerShield, 1
    jne cpoc_real_pen
    mov playerShield, 0
    call PlaySoundShield
    jmp cpoc_next

cpoc_real_pen:
    inc carCollisions
    add totalPenalties, 15
    push PENALTY_CAR
    call AddScore
    push 0
    call ApplySlowdown
    call PlaySoundCrash

cpoc_next:
    inc ecx
    jmp cpoc_loop

cpoc_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
CheckPlayerOpponentCollisions ENDP


; UpdateCarTick(carIdx)
; Stack: [ebp+8] = carIdx (0..4)
; Updates timers, AI lane changes (Level 2), vertical advancement, and laps.

UpdateCarTick PROC
    push ebp
    mov ebp, esp
    push eax
    push ebx
    push ecx
    push edx
    push esi

    mov esi, [ebp+8]
    cmp carFinished[esi*4], 1
    je uct_done

    ; Decrement active timers
    cmp carBoostTimer[esi*4], 0
    jle uct_t_slow
    dec carBoostTimer[esi*4]
uct_t_slow:
    cmp carSlowTimer[esi*4], 0
    jle uct_t_oc
    dec carSlowTimer[esi*4]
uct_t_oc:
    cmp carObstCooldown[esi*4], 0
    jle uct_t_cc
    dec carObstCooldown[esi*4]
uct_t_cc:
    cmp carColCooldown[esi*4], 0
    jle uct_ai_lane
    dec carColCooldown[esi*4]

uct_ai_lane:
    cmp esi, 0
    je uct_calc_speed
    cmp laneChangeEnabled, 1
    jne uct_calc_speed

    ; Level 2 Opponent random lane changing
    dec carSteerTimer[esi*4]
    cmp carSteerTimer[esi*4], 0
    jg uct_steer_move

    mov eax, 16
    call RandomRange
    add eax, 8
    mov carSteerTimer[esi*4], eax

    mov eax, 5
    call RandomRange
    cmp eax, 0
    je uct_dir_left
    cmp eax, 1
    je uct_dir_right
    mov carSteerDir[esi*4], 0
    jmp uct_steer_move
uct_dir_left:
    mov carSteerDir[esi*4], -1
    jmp uct_steer_move
uct_dir_right:
    mov carSteerDir[esi*4], 1

uct_steer_move:
    ; Change X once every 3 ticks when carSteerDir != 0
    mov eax, frameTickCount
    and eax, 3
    cmp eax, 0
    jne uct_calc_speed
    mov edx, carSteerDir[esi*4]
    cmp edx, 0
    je uct_calc_speed

    mov ebx, carX[esi*4]
    add ebx, edx

    ; Check left/right track boundaries
    cmp ebx, roadLeft
    jl uct_ai_wall_hit
    mov eax, ebx
    add eax, 2
    cmp eax, roadRight
    jg uct_ai_wall_hit

    ; Must not drive through another car
    push carY[esi*4]
    push ebx
    push esi
    call WillCarOverlapAny
    cmp eax, 1
    je uct_ai_flip_dir

    mov carX[esi*4], ebx
    jmp uct_calc_speed

uct_ai_wall_hit:
    ; Opponent touched boundary -> slow down and reverse direction
    push esi
    call ApplySlowdown
uct_ai_flip_dir:
    neg carSteerDir[esi*4]

uct_calc_speed:
    mov eax, carBaseSpeed[esi*4]
    cmp esi, 0
    je uct_mod_timers

    ; Slight random pace variation for AI opponents (-1..+1)
    mov ecx, frameTickCount
    add ecx, esi
    and ecx, 7
    cmp ecx, 0
    jne uct_ai_jit2
    inc eax
    jmp uct_mod_timers
uct_ai_jit2:
    cmp ecx, 4
    jne uct_mod_timers
    cmp eax, 5
    jle uct_mod_timers
    dec eax

uct_mod_timers:
    cmp carBoostTimer[esi*4], 0
    jle uct_chk_slow_spd
    add eax, 6
uct_chk_slow_spd:
    cmp carSlowTimer[esi*4], 0
    jle uct_clamp_spd
    sub eax, 4
uct_clamp_spd:
    cmp eax, 3
    jge uct_add_accum
    mov eax, 3

uct_add_accum:
    add carAccum[esi*4], eax
    cmp carAccum[esi*4], ACCUM_THRESHOLD
    jl uct_done
    sub carAccum[esi*4], ACCUM_THRESHOLD

    ; Advance 1 row upward toward Finish Line
    mov edx, carY[esi*4]
    dec edx
    cmp edx, FINISH_LINE_Y
    jle uct_lap_crossed

    ; Prevent AI from driving vertically through another car
    cmp esi, 0
    je uct_apply_y
    push edx
    push carX[esi*4]
    push esi
    call WillCarOverlapAny
    cmp eax, 1
    je uct_done

uct_apply_y:
    mov carY[esi*4], edx
    jmp uct_done

uct_lap_crossed:
    inc carLap[esi*4]
    cmp carLap[esi*4], TOTAL_LAPS
    jge uct_car_finished

    ; Reset car to starting grid for next lap
    mov carY[esi*4], CAR_START_Y
    mov carAccum[esi*4], 0

    cmp esi, 0
    jne uct_done

    ; Player completed Lap 1 or Lap 2
    push SCORE_LAP
    call AddScore
    call PlaySoundLap
    mov playerGraceTimer, LAP_GRACE_TICKS

    ; Erase old lap items and spawn fresh items for new lap
    call ClearAndRespawnLapItems
    jmp uct_done

uct_car_finished:
    mov carFinished[esi*4], 1
    mov eax, nextFinishRank
    mov carFinishRank[esi*4], eax
    dec eax
    mov rankToCarIdx[eax*4], esi
    inc nextFinishRank

    cmp esi, 0
    jne uct_done

    ; Player completed Lap 3!
    push SCORE_LAP
    call AddScore
    mov raceCompletedFlag, 1

uct_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    pop ebp
    ret 4
UpdateCarTick ENDP


; ClearAndRespawnLapItems PROC
; Cleanly erases remaining items on screen before generating new lap items.

ClearAndRespawnLapItems PROC
    push ecx
    push eax

    xor ecx, ecx
crl_c:
    cmp ecx, activeCoinCount
    jge crl_b_start
    cmp coinActive[ecx*4], 1
    jne crl_c_n
    mov coinActive[ecx*4], 0
    push coinY[ecx*4]
    push coinX[ecx*4]
    call DrawTrackTileAt
    mov eax, coinX[ecx*4]
    inc eax
    push coinY[ecx*4]
    push eax
    call DrawTrackTileAt
crl_c_n:
    inc ecx
    jmp crl_c

crl_b_start:
    xor ecx, ecx
crl_b:
    cmp ecx, activeBoostCount
    jge crl_s_start
    cmp boostActive[ecx*4], 1
    jne crl_b_n
    mov boostActive[ecx*4], 0
    push boostY[ecx*4]
    push boostX[ecx*4]
    call DrawTrackTileAt
    mov eax, boostX[ecx*4]
    inc eax
    push boostY[ecx*4]
    push eax
    call DrawTrackTileAt
crl_b_n:
    inc ecx
    jmp crl_b

crl_s_start:
    xor ecx, ecx
crl_s:
    cmp ecx, activeShieldCount
    jge crl_o_start
    cmp shieldActive[ecx*4], 1
    jne crl_s_n
    mov shieldActive[ecx*4], 0
    push shieldY[ecx*4]
    push shieldX[ecx*4]
    call DrawTrackTileAt
    mov eax, shieldX[ecx*4]
    inc eax
    push shieldY[ecx*4]
    push eax
    call DrawTrackTileAt
crl_s_n:
    inc ecx
    jmp crl_s

crl_o_start:
    xor ecx, ecx
crl_o:
    cmp ecx, activeObstCount
    jge crl_respawn
    cmp obstActive[ecx*4], 1
    jne crl_o_n
    mov obstActive[ecx*4], 0
    push obstY[ecx*4]
    push obstX[ecx*4]
    call DrawTrackTileAt
    mov eax, obstX[ecx*4]
    inc eax
    push obstY[ecx*4]
    push eax
    call DrawTrackTileAt
    inc eax
    push obstY[ecx*4]
    push eax
    call DrawTrackTileAt
crl_o_n:
    inc ecx
    jmp crl_o

crl_respawn:
    call SpawnLapItems
    call DrawAllItems

    pop eax
    pop ecx
    ret
ClearAndRespawnLapItems ENDP


; FinalizeRaceRankings PROC
; Assigns remaining ranks to unfinished opponents when Player finishes Lap 3
; and awards Player's finish position bonus.

FinalizeRaceRankings PROC
    push eax
    push ebx
    push ecx
    push edx
    push esi

frr_next_slot:
    cmp nextFinishRank, NUM_CARS
    jg frr_award_bonus

    ; Find unfinished opponent with highest progress (lap*100 + (24-y))
    mov esi, -1
    mov ebx, -1
    mov ecx, 1
frr_find_best:
    cmp ecx, NUM_CARS
    jge frr_commit_best
    cmp carFinished[ecx*4], 1
    je frr_fb_next

    mov eax, carLap[ecx*4]
    imul eax, eax, 100
    mov edx, CAR_START_Y
    sub edx, carY[ecx*4]
    add eax, edx
    cmp eax, ebx
    jle frr_fb_next
    mov ebx, eax
    mov esi, ecx
frr_fb_next:
    inc ecx
    jmp frr_find_best

frr_commit_best:
    cmp esi, -1
    je frr_award_bonus
    mov carFinished[esi*4], 1
    mov eax, nextFinishRank
    mov carFinishRank[esi*4], eax
    dec eax
    mov rankToCarIdx[eax*4], esi
    inc nextFinishRank
    jmp frr_next_slot

frr_award_bonus:
    mov eax, carFinishRank[0]
    dec eax
    cmp eax, 0
    jl frr_done
    cmp eax, NUM_CARS - 1
    jg frr_done
    mov eax, rankBonusTable[eax*4]
    mov finishBonusAwarded, eax
    push eax
    call AddScore

frr_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    pop eax
    ret
FinalizeRaceRankings ENDP


; ShowPauseScreen PROC -> EAX = 0 (Resume) or 1 (Quit to Start)
; Freezes gameplay & timers, renders centered overlay box, and cleanly restores
; the arena on Resume without leftover pause text or new countdown.

ShowPauseScreen PROC
    push ebx
    push ecx
    push edx

    call GetMseconds
    mov pauseStartMs, eax
    call PlaySoundClick

    push (white + blue * 16)
    push (yellow + blue * 16)
    push 9
    push 46
    push 10
    push 37
    call DrawBox

    push (yellow + blue * 16)
    push OFFSET strPauseTitle
    push 11
    push 54
    call DrawStrAt

    push (white + blue * 16)
    push OFFSET strPauseInfo
    push 13
    push 41
    call DrawStrAt

    push (lightGreen + blue * 16)
    push OFFSET strPauseOpt1
    push 15
    push 45
    call DrawStrAt

    push (lightRed + blue * 16)
    push OFFSET strPauseOpt2
    push 16
    push 45
    call DrawStrAt

    call FlushKeys

sps_wait_key:
    call ReadChar
    cmp al, 'p'
    je sps_resume
    cmp al, 'P'
    je sps_resume
    cmp al, '1'
    je sps_resume
    cmp al, '2'
    je sps_quit
    cmp al, 'x'
    je sps_quit
    cmp al, 'X'
    je sps_quit
    jmp sps_wait_key

sps_resume:
    call PlaySoundClick
    call FlushKeys
    call GetMseconds
    sub eax, pauseStartMs
    add pausedTotalMs, eax

    ; Cleanly redraw full track, items, cars, and HUD (zero leftover text)
    call DrawArenaStatic
    call DrawAllItems
    call DrawAllCars
    mov lastHudSec, 0FFFFFFFFh
    call UpdateHud

    xor eax, eax
    jmp sps_done

sps_quit:
    call PlaySoundClick
    mov eax, 1

sps_done:
    pop edx
    pop ecx
    pop ebx
    ret
ShowPauseScreen ENDP


; PlayRaceLevel PROC
; Initializes level, draws arena, runs countdown, and executes race loop.

PlayRaceLevel PROC
    push eax
    push ecx

    push currentLevel
    call InitLevelConfig

    call DrawArenaStatic
    call DrawAllItems
    call DrawAllCars
    call UpdateHud
    call RunCountdown

    call GetMseconds
    mov raceStartMs, eax
    mov pausedTotalMs, 0
    mov lastHudSec, 0FFFFFFFFh

prl_loop:
    inc frameTickCount

    ; Decrement player-specific timers
    cmp playerGraceTimer, 0
    jle prl_w_cool
    dec playerGraceTimer
prl_w_cool:
    cmp playerWallCooldown, 0
    jle prl_save_prev
    dec playerWallCooldown

prl_save_prev:
    xor ecx, ecx
prl_prev_loop:
    cmp ecx, NUM_CARS
    jge prl_poll_input
    mov eax, carX[ecx*4]
    mov carPrevX[ecx*4], eax
    mov eax, carY[ecx*4]
    mov carPrevY[ecx*4], eax
    inc ecx
    jmp prl_prev_loop

prl_poll_input:
    call ReadKey
    jz prl_update_cars

    ; Check Pause ('P'/'p') and Quit ('X'/'x')
    cmp al, 'p'
    je prl_do_pause
    cmp al, 'P'
    je prl_do_pause
    cmp al, 'x'
    je prl_do_quit
    cmp al, 'X'
    je prl_do_quit

    movzx ecx, ah                       ; scan code
    movzx eax, al                       ; ascii char
    push ecx
    push eax
    call HandlePlayerInput
    jmp prl_update_cars

prl_do_pause:
    call ShowPauseScreen
    cmp eax, 1
    je prl_do_quit
    jmp prl_loop

prl_do_quit:
    call PlaySoundClick
    mov quitToMenuFlag, 1
    jmp prl_exit

prl_update_cars:
    xor ecx, ecx
prl_car_upd_loop:
    cmp ecx, NUM_CARS
    jge prl_collisions
    push ecx
    call UpdateCarTick
    cmp raceCompletedFlag, 1
    je prl_finish_race
    inc ecx
    jmp prl_car_upd_loop

prl_collisions:
    xor ecx, ecx
prl_col_loop:
    cmp ecx, NUM_CARS
    jge prl_p_vs_ai
    push ecx
    call CheckCarItemCollisions
    inc ecx
    jmp prl_col_loop

prl_p_vs_ai:
    call CheckPlayerOpponentCollisions

    ; Flicker-free redraw: erase ONLY moved/finished cars at previous coords
    xor ecx, ecx
prl_erase_loop:
    cmp ecx, NUM_CARS
    jge prl_draw_loop_start
    cmp carFinished[ecx*4], 1
    jne prl_chk_moved
    ; Ensure finished AI car is erased once when it reaches finish line
    cmp carPrevY[ecx*4], 0
    je prl_erase_next
    push ecx
    call EraseCarAtPrev
    mov carPrevY[ecx*4], 0
    jmp prl_erase_next

prl_chk_moved:
    mov eax, carX[ecx*4]
    cmp eax, carPrevX[ecx*4]
    jne prl_do_erase
    mov eax, carY[ecx*4]
    cmp eax, carPrevY[ecx*4]
    je prl_erase_next
prl_do_erase:
    push ecx
    call EraseCarAtPrev
prl_erase_next:
    inc ecx
    jmp prl_erase_loop

prl_draw_loop_start:
    call DrawAllCars
    call UpdateHud

    mov eax, FRAME_DELAY_MS
    call Delay
    jmp prl_loop

prl_finish_race:
    ; Erase all remaining cars cleanly, finalize rankings, play victory chime
    call FinalizeRaceRankings
    call PlaySoundFinish

prl_exit:
    pop ecx
    pop eax
    ret
PlayRaceLevel ENDP


; ShowResultScreen PROC -> Returns EAX = selected menu choice
; Displays race stats, finishing order of all 5 cars, high score, and options.

ShowResultScreen PROC
    push ebx
    push ecx
    push edx
    push esi

    call CheckAndUpdateHighScore

    mov eax, ATTR_DEFAULT
    call SetTextColor
    call Clrscr

    push ATTR_DEFAULT
    push ATTR_TITLE_GOLD
    push 28
    push 114
    push 1
    push 3
    call DrawBox

    ; Header banner
    cmp currentLevel, 1
    jne srs_hdr_l2
    push ATTR_TITLE_CYAN
    push OFFSET strResTitle1
    push 2
    push 41
    call DrawStrAt
    jmp srs_new_hi_chk
srs_hdr_l2:
    push ATTR_TITLE_GOLD
    push OFFSET strResTitle2
    push 2
    push 39
    call DrawStrAt

srs_new_hi_chk:
    cmp isNewHighScore, 1
    jne srs_left_panel
    push (yellow + red * 16)
    push OFFSET strResNewHi
    push 4
    push 45
    call DrawStrAt

srs_left_panel:
    ; Left Box: Driver Statistics
    push (white + blue * 16)
    push (lightCyan + blue * 16)
    push 17
    push 54
    push 6
    push 7
    call DrawBox

    push (white + blue * 16)
    push OFFSET strResRacer
    push 8
    push 10
    call DrawStrAt
    push (yellow + blue * 16)
    push OFFSET playerName
    push 8
    push 29
    call DrawStrAt

    push (white + blue * 16)
    push OFFSET strResLevel
    push 9
    push 10
    call DrawStrAt
    push (lightCyan + blue * 16)
    push currentLevel
    push 9
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResPos
    push 10
    push 10
    call DrawStrAt
    mov eax, carFinishRank[0]
    dec eax
    push 78
    push OFFSET formatBuf
    push strResRankPtrs[eax*4]
    call CopyStr
    push 78
    push OFFSET strResOf5
    push OFFSET formatBuf
    call AppendStr
    push OFFSET tempNumBuf
    push finishBonusAwarded
    call UintToStr
    push 78
    push OFFSET tempNumBuf
    push OFFSET formatBuf
    call AppendStr
    push 78
    push OFFSET strResCloseParen
    push OFFSET formatBuf
    call AppendStr
    push (lightGreen + blue * 16)
    push OFFSET formatBuf
    push 10
    push 29
    call DrawStrAt

    push (white + blue * 16)
    push OFFSET strResScore
    push 12
    push 10
    call DrawStrAt
    push (yellow + blue * 16)
    push playerScore
    push 12
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResCoins
    push 13
    push 10
    call DrawStrAt
    push (yellow + blue * 16)
    push coinsCollected
    push 13
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResBoosts
    push 14
    push 10
    call DrawStrAt
    push (lightCyan + blue * 16)
    push boostersCollected
    push 14
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResShields
    push 15
    push 10
    call DrawStrAt
    push (lightCyan + blue * 16)
    push shieldsCollected
    push 15
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResPenalties
    push 16
    push 10
    call DrawStrAt
    push (lightRed + blue * 16)
    push totalPenalties
    push 16
    push 30
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResColls
    push 17
    push 10
    call DrawStrAt
    push (lightRed + blue * 16)
    push carCollisions
    push 17
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResObsts
    push 18
    push 10
    call DrawStrAt
    push (lightRed + blue * 16)
    push obstacleHits
    push 18
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResWalls
    push 19
    push 10
    call DrawStrAt
    push (lightRed + blue * 16)
    push boundaryHits
    push 19
    push 29
    call DrawDecAt

    push (white + blue * 16)
    push OFFSET strResTime
    push 20
    push 10
    call DrawStrAt
    push OFFSET tempNumBuf
    push raceElapsedSec
    call UintToStr
    push 78
    push OFFSET formatBuf
    push OFFSET tempNumBuf
    call CopyStr
    push 78
    push OFFSET strTimeUnit
    push OFFSET formatBuf
    call AppendStr
    push (white + blue * 16)
    push OFFSET formatBuf
    push 20
    push 29
    call DrawStrAt

    push (white + blue * 16)
    push OFFSET strResHi
    push 21
    push 10
    call DrawStrAt
    push OFFSET tempNumBuf
    push highScore
    call UintToStr
    push 78
    push OFFSET formatBuf
    push OFFSET tempNumBuf
    call CopyStr
    push 78
    push OFFSET strPtsByLbl
    push OFFSET formatBuf
    call AppendStr
    push 78
    push OFFSET highScoreName
    push OFFSET formatBuf
    call AppendStr
    push (yellow + blue * 16)
    push OFFSET formatBuf
    push 21
    push 29
    call DrawStrAt

    ; Right Box: Finishing Order of all 5 cars
    push (white + black * 16)
    push (yellow + black * 16)
    push 17
    push 48
    push 6
    push 65
    call DrawBox

    push ATTR_TITLE_GOLD
    push OFFSET strResStandHdr
    push 8
    push 78
    call DrawStrAt

    xor ecx, ecx
srs_stand_loop:
    cmp ecx, NUM_CARS
    jge srs_options
    mov edx, 10
    add edx, ecx
    add edx, ecx                        ; rows 10, 12, 14, 16, 18

    push ATTR_HUD_BAR
    push strResRankPtrs[ecx*4]
    push edx
    push 70
    call DrawStrAt

    mov esi, rankToCarIdx[ecx*4]
    push carHudAttrs[esi*4]
    push carFullNamePtrs[esi*4]
    push edx
    push 77
    call DrawStrAt

    cmp esi, 0
    jne srs_stand_next
    push ATTR_TITLE_GOLD
    push OFFSET playerName
    push edx
    push 91
    call DrawStrAt

srs_stand_next:
    inc ecx
    jmp srs_stand_loop

srs_options:
    cmp currentLevel, 1
    jne srs_opt_l2
    push ATTR_TITLE_GREEN
    push OFFSET strResOptNext
    push 25
    push 28
    call DrawStrAt
    jmp srs_hint
srs_opt_l2:
    push ATTR_TITLE_GREEN
    push OFFSET strResOptEnd
    push 25
    push 37
    call DrawStrAt

srs_hint:
    push ATTR_TITLE_CYAN
    push OFFSET strResPressHint
    push 27
    push 39
    call DrawStrAt

    call FlushKeys

srs_wait_choice:
    call ReadChar
    cmp al, '1'
    je srs_c1
    cmp al, '2'
    je srs_c2
    cmp currentLevel, 1
    jne srs_wait_choice
    cmp al, '3'
    je srs_c3
    jmp srs_wait_choice

srs_c1:
    call PlaySoundClick
    mov eax, 1
    jmp srs_done
srs_c2:
    call PlaySoundClick
    mov eax, 2
    jmp srs_done
srs_c3:
    call PlaySoundClick
    mov eax, 3

srs_done:
    pop esi
    pop edx
    pop ecx
    pop ebx
    ret
ShowResultScreen ENDP

END main
