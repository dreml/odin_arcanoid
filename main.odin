package arcanoid

import "core:math/linalg"
import rl "vendor:raylib"

SCREEN_HEIGHT :: 1280
SCREEN_WIDTH :: 1280
SCREEN_SIZE :: 320

BALL_RADIUS :: 20
BALL_START_Y :: 900
BALL_SPEED :: 500

PLATFORM_WIDTH :: 300
PLATFORM_HEIGHT :: 30
PLATFORM_Y :: 1150
PLATFORM_SPEED :: 500

BLOCKS_OFFSET_X :: 160
BLOCKS_OFFSET_Y :: 100
BLOCKS_NUM_X :: 12
BLOCKS_NUM_Y :: 8
BLOCK_WIDTH :: 80
BLOCK_HEIGHT :: 40

Game :: struct {
	platform: Platform,
	ball:     Ball,
	blocks:   [BLOCKS_NUM_X][BLOCKS_NUM_Y]bool,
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

main :: proc() {
	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "Arcanoid")
	rl.SetTargetFPS(144)

	restart()

	for !rl.WindowShouldClose() {
		movePlatform()
		moveBall()

		// render
		rl.BeginDrawing()
		rl.ClearBackground(rl.SKYBLUE)

		rl.DrawRectangleRec(getPlatformRec(), rl.BLUE)
		rl.DrawCircleV(game.ball.position, BALL_RADIUS, rl.RED)
		renderBlocks()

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

isBlockExist :: proc(x, y: int) -> bool {
	return x >= 0 && y >= 0 && x < BLOCKS_NUM_X && y < BLOCKS_NUM_Y && game.blocks[x][y]
}

reflect :: proc(direction, normal: rl.Vector2) -> rl.Vector2 {
	newDirection := linalg.reflect(direction, linalg.normalize(normal))
	return linalg.normalize(newDirection)
}

restart :: proc() {
	using game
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
		position.y = SCREEN_HEIGHT - BALL_RADIUS
		direction = reflect(direction, {0, -1})
	}

	// platform collision
	if rl.CheckCollisionCircleRec(position, BALL_RADIUS, getPlatformRec()) {
		platformCenter := getPlatformCenter()
		if position.y > platformCenter.y {
			direction = reflect(direction, {0, 1})
		}
		if position.y < platformCenter.y {
			direction = reflect(direction, {0, -1})
		}
	}

	// blocks collision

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
