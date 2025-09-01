package arcanoid

import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:math/rand"
import rl "vendor:raylib"

SCREEN_HEIGHT :: 1280
SCREEN_WIDTH :: 1280
SCREEN_SIZE :: 320

BALL_RADIUS :: 20
BALL_START_Y :: 900
BALL_SPEED :: 1000

PLATFORM_WIDTH :: 300
PLATFORM_HEIGHT :: 30
PLATFORM_Y :: 1150
PLATFORM_SPEED :: 700

BLOCKS_OFFSET_X :: 160
BLOCKS_OFFSET_Y :: 100
BLOCKS_NUM_X :: 12
BLOCKS_NUM_Y :: 8
BLOCK_WIDTH :: 80
BLOCK_HEIGHT :: 40

Game :: struct {
	isStarted:  bool,
	isGameOver: bool,
	platform:   Platform,
	ball:       Ball,
	blocks:     [BLOCKS_NUM_X][BLOCKS_NUM_Y]bool,
	score:      int,
}

Platform :: struct {
	position: f32,
	velocity: rl.Vector2,
}

Ball :: struct {
	position:  rl.Vector2,
	direction: rl.Vector2,
}

game: Game
gameOverSfx: rl.Sound
hitPlatformSfx: rl.Sound
hitBlockSfx: rl.Sound

main :: proc() {
	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "Arcanoid")
	rl.InitAudioDevice()
	rl.SetTargetFPS(144)

	gameOverSfx = rl.LoadSound("game_over.wav")
	hitPlatformSfx = rl.LoadSound("hit_paddle.wav")
	hitBlockSfx = rl.LoadSound("hit_block.wav")

	restart()

	for !rl.WindowShouldClose() {
		if !game.isStarted {
			game.ball.position = {
				SCREEN_WIDTH / 2 + f32(math.cos(rl.GetTime()) * SCREEN_SIZE / 2.5),
				BALL_START_Y,
			}

			if rl.IsKeyPressed(.SPACE) {
				ballToPlatformDir := getPlatformCenter() - game.ball.position
				game.ball.direction = linalg.normalize0(ballToPlatformDir)
				game.isStarted = true
			}
		} else if game.isGameOver {
			if rl.IsKeyPressed(.SPACE) {
				restart()
			}
		} else {
			movePlatform()
			moveBall()
		}

		// render
		rl.BeginDrawing()
		rl.ClearBackground(rl.SKYBLUE)

		camera := rl.Camera2D {
			zoom = f32(rl.GetScreenHeight() / 1280),
		}

		rl.BeginMode2D(camera)

		rl.DrawRectangleRec(getPlatformRec(), rl.BLUE)
		rl.DrawCircleV(game.ball.position, BALL_RADIUS, rl.RED)
		renderBlocks()
		rl.DrawText(fmt.ctprint(game.score), 5, 5, 30, rl.WHITE)

		if !game.isStarted {
			startText := fmt.ctprint("Press SPACE to start")
			textWidth := rl.MeasureText(startText, 50)
			rl.DrawText(
				startText,
				SCREEN_WIDTH / 2 - textWidth / 2,
				BALL_START_Y - 30,
				50,
				rl.WHITE,
			)
		} else if game.isGameOver {
			gameOverText := fmt.ctprintf("Score: %v. Press SPACE to restart", game.score)
			textWidth := rl.MeasureText(gameOverText, 50)
			rl.DrawText(
				gameOverText,
				SCREEN_WIDTH / 2 - textWidth / 2,
				BALL_START_Y - 30,
				50,
				rl.WHITE,
			)
		}

		rl.EndMode2D()
		rl.EndDrawing()
	}

	rl.CloseWindow()
}

getBlockRec :: proc(x, y: int) -> rl.Rectangle {
	return {
		f32(BLOCKS_OFFSET_X + x * BLOCK_WIDTH),
		f32(BLOCKS_OFFSET_Y + y * BLOCK_HEIGHT),
		BLOCK_WIDTH,
		BLOCK_HEIGHT,
	}
}

getBlockCenter :: proc(x, y: int) -> rl.Vector2 {
	return {
		f32(BLOCKS_OFFSET_X + x * BLOCK_WIDTH + BLOCK_WIDTH * 0.5),
		f32(BLOCKS_OFFSET_Y + y * BLOCK_HEIGHT + BLOCK_HEIGHT * 0.5),
	}
}

isBlockExist :: proc(x, y: int) -> bool {
	return x >= 0 && y >= 0 && x < BLOCKS_NUM_X && y < BLOCKS_NUM_Y && game.blocks[x][y]
}

reflect :: proc(direction, normal: rl.Vector2) -> rl.Vector2 {
	newDirection := linalg.reflect(direction, linalg.normalize(normal))
	return linalg.normalize(newDirection)
}

restart :: proc() {
	using game

	isStarted = false
	isGameOver = false
	score = 0

	platform.position = SCREEN_WIDTH / 2 - PLATFORM_WIDTH / 2
	ball.position = {SCREEN_WIDTH / 2, BALL_START_Y}
	ball.direction = {1, 1}

	for x in 0 ..< BLOCKS_NUM_X {
		for y in 0 ..< BLOCKS_NUM_Y {
			blocks[x][y] = true
		}
	}
}

getPlatformRec :: proc() -> rl.Rectangle {
	return {game.platform.position, PLATFORM_Y, PLATFORM_WIDTH, PLATFORM_HEIGHT}
}

getPlatformCenter :: proc() -> rl.Vector2 {
	return game.platform.position + rl.Vector2{PLATFORM_WIDTH / 2, PLATFORM_HEIGHT / 2}
}

movePlatform :: proc() {
	platformDirection: f32
	if rl.IsKeyDown(.LEFT) {
		platformDirection = -1
	}
	if rl.IsKeyDown(.RIGHT) {
		platformDirection = 1
	}

	using game.platform
	platformPosition := position + platformDirection * PLATFORM_SPEED * rl.GetFrameTime()
	position = clamp(platformPosition, 0, SCREEN_WIDTH - PLATFORM_WIDTH)
}

moveBall :: proc() {
	using game.ball

	position += direction * BALL_SPEED * rl.GetFrameTime()

	// screen size limits
	if position.x - BALL_RADIUS < 0 {
		position.x = BALL_RADIUS
		direction = reflect(direction, {1, 0})
	}
	if position.x + BALL_RADIUS > SCREEN_WIDTH {
		position.x = SCREEN_WIDTH - BALL_RADIUS
		direction = reflect(direction, {-1, 0})
	}
	if position.y - BALL_RADIUS < 0 {
		position.y = BALL_RADIUS
		direction = reflect(direction, {0, 1})
	}
	if position.y + BALL_RADIUS > SCREEN_HEIGHT {
		game.isGameOver = true
		rl.PlaySound(gameOverSfx)
		//position.y = SCREEN_HEIGHT - BALL_RADIUS
		//direction = reflect(direction, {0, -1})
	}

	// platform collision
	platformRec := getPlatformRec()
	if rl.CheckCollisionCircleRec(position, BALL_RADIUS, platformRec) {
		if position.y < platformRec.y {
			direction = reflect(direction, {0, -1})
			position.y = platformRec.y - BALL_RADIUS
		}
		if position.y > platformRec.y {
			direction = reflect(direction, {0, 1})
			position.y = platformRec.y + platformRec.height + BALL_RADIUS
		}
		rl.PlaySound(hitPlatformSfx)
	}

	// blocks collision
	blocksLoop: for x in 0 ..< BLOCKS_NUM_X {
		for y in 0 ..< BLOCKS_NUM_Y {
			if !isBlockExist(x, y) ||
			   !rl.CheckCollisionCircleRec(position, BALL_RADIUS, getBlockRec(x, y)) {
				continue
			}

			reflectNormal: rl.Vector2
			blockRec := getBlockRec(x, y)
			if position.x < blockRec.x {
				reflectNormal += {-1, 0}
			}
			if position.x > blockRec.x + BLOCK_WIDTH {
				reflectNormal += {1, 0}
			}
			if position.y < blockRec.y {
				reflectNormal += {0, -1}
			}
			if position.y > blockRec.y + BLOCK_HEIGHT {
				reflectNormal += {0, 1}
			}

			if isBlockExist(x + int(reflectNormal.x), y) {
				reflectNormal.x = 0
			}
			if isBlockExist(x, y + int(reflectNormal.y)) {
				reflectNormal.y = 0
			}

			if reflectNormal != 0 {
				direction = reflect(direction, reflectNormal)
			}

			game.blocks[x][y] = false
			game.score += 1
			rl.SetSoundPitch(hitBlockSfx, rand.float32_range(0.8, 1.2))
			rl.PlaySound(hitBlockSfx)

			break blocksLoop
		}
	}

}

renderBlocks :: proc() {
	for x in 0 ..< BLOCKS_NUM_X {
		for y in 0 ..< BLOCKS_NUM_Y {
			if !game.blocks[x][y] {
				continue
			}

			blockRec := getBlockRec(x, y)
			topLeft := rl.Vector2{blockRec.x, blockRec.y}
			topRight := rl.Vector2{blockRec.x + blockRec.width, blockRec.y}
			bottomLeft := rl.Vector2{blockRec.x, blockRec.y + blockRec.height}
			bottomRight := rl.Vector2{blockRec.x + blockRec.width, blockRec.y + blockRec.height}

			rl.DrawRectangleRec(blockRec, rl.GRAY)
			rl.DrawLineEx(topLeft, topRight, 1, rl.BLACK)
			rl.DrawLineEx(topLeft, bottomLeft, 1, rl.BLACK)
			rl.DrawLineEx(topRight, bottomRight, 1, rl.BLACK)
			rl.DrawLineEx(bottomLeft, bottomRight, 1, rl.BLACK)
		}
	}
}
