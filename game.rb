# Sudoku - built with Taylor (mruby + raylib).
Taylor.setup
$: << './vendor'

WIDTH = 984
HEIGHT = 640
Window.open(width: WIDTH, height: HEIGHT, title: "Sudoku")
# Window/taskbar icon (Windows, Linux). macOS uses the .app bundle icon instead.
unless Taylor::Platform.osx?
  begin
    Window.icon = Image.new("./assets/icon.png")
  rescue StandardError => e
    puts "Window icon not set: #{e.message}"
  end
end
Window.target_frame_rate = Monitor.current.refresh_rate

srand(Time.now.to_i) rescue nil

# ---------- Colours ----------
BG          = Colour[244, 241, 234, 255]
BOARD_BG    = Colour[255, 255, 255, 255]
LINE_THIN   = Colour[200, 196, 188, 255]
LINE_THICK  = Colour[52, 52, 60, 255]
SEL_AREA    = Colour[228, 234, 244, 255]
SEL_CELL    = Colour[187, 210, 245, 255]
SAME_NUM    = Colour[204, 220, 246, 255]
CONFLICT_BG = Colour[250, 214, 214, 255]
GIVEN_TXT   = Colour[40, 40, 48, 255]
USER_TXT    = Colour[44, 98, 196, 255]
WRONG_TXT   = Colour[214, 56, 56, 255]
NOTE_TXT    = Colour[120, 120, 130, 255]
BTN         = Colour[255, 255, 255, 255]
BTN_HOVER   = Colour[232, 238, 248, 255]
BTN_ACTIVE  = Colour[44, 98, 196, 255]
BTN_LINE    = Colour[200, 196, 188, 255]
MUTED       = Colour[120, 120, 130, 255]
OVERLAY     = Colour[20, 20, 28, 170]

CELL = 64
BOARD_X = 32
BOARD_Y = 32
BOARD = CELL * 9
PANEL_X = BOARD_X + BOARD + 36

DIFFICULTIES = { "Easy" => 38, "Medium" => 48, "Hard" => 54 }

FONT = Font.default

# ---------- Sudoku logic ----------
module Sudoku
  extend self

  def peers_ok?(g, idx, v)
    r = idx / 9
    c = idx % 9
    9.times do |i|
      return false if g[r * 9 + i] == v
      return false if g[i * 9 + c] == v
    end
    br = (r / 3) * 3
    bc = (c / 3) * 3
    3.times do |dr|
      3.times do |dc|
        return false if g[(br + dr) * 9 + bc + dc] == v
      end
    end
    true
  end

  def candidates(g, idx)
    (1..9).select { |v| peers_ok?(g, idx, v) }
  end

  # Find the empty cell with the fewest candidates (MRV).
  def best_cell(g)
    best = nil
    best_c = nil
    81.times do |i|
      next unless g[i] == 0
      c = candidates(g, i)
      if best.nil? || c.size < best_c.size
        best = i
        best_c = c
        return [best, best_c] if c.size <= 1
      end
    end
    [best, best_c]
  end

  # Count solutions, stopping at limit.
  def count_solutions(g, limit = 2)
    idx, cands = best_cell(g)
    return 1 if idx.nil?
    total = 0
    cands.each do |v|
      g[idx] = v
      total += count_solutions(g, limit)
      g[idx] = 0
      return total if total >= limit
    end
    total
  end

  def fill(g)
    idx, cands = best_cell(g)
    return true if idx.nil?
    cands.shuffle.each do |v|
      g[idx] = v
      return true if fill(g)
    end
    g[idx] = 0
    false
  end

  def generate(holes)
    solution = Array.new(81, 0)
    fill(solution)
    puzzle = solution.dup
    removed = 0
    (0...81).to_a.shuffle.each do |i|
      break if removed >= holes
      keep = puzzle[i]
      puzzle[i] = 0
      if count_solutions(puzzle.dup) == 1
        removed += 1
      else
        puzzle[i] = keep
      end
    end
    [puzzle, solution]
  end
end

# ---------- Game state ----------
class Game
  attr_reader :grid, :given, :solution, :notes, :selected, :mistakes,
              :difficulty, :notes_mode, :won, :elapsed

  def initialize
    @difficulty = "Medium"
    new_game
  end

  def new_game(diff = @difficulty)
    @difficulty = diff
    puzzle, @solution = Sudoku.generate(DIFFICULTIES[diff])
    @grid = puzzle
    @given = puzzle.map { |v| v != 0 }
    @notes = Array.new(81) { [] }
    @selected = @given.index(false) || 0
    @mistakes = 0
    @notes_mode = false
    @won = false
    @elapsed = 0.0
    @history = []
  end

  def tick(dt)
    @elapsed += dt unless @won
  end

  def select(idx)
    @selected = idx
  end

  def move(dr, dc)
    r = (@selected / 9 + dr) % 9
    c = (@selected % 9 + dc) % 9
    @selected = r * 9 + c
  end

  def toggle_notes
    @notes_mode = !@notes_mode
  end

  def input(v)
    return if @won || @given[@selected]
    if @notes_mode
      return if @grid[@selected] != 0
      push_history
      n = @notes[@selected]
      if n.include?(v)
        n.delete(v)
      else
        n << v
        n.sort!
      end
      return
    end
    return if @grid[@selected] == v
    push_history
    @grid[@selected] = v
    @notes[@selected] = []
    if v != @solution[@selected]
      @mistakes += 1
    else
      clear_peer_notes(@selected, v)
    end
    check_win
  end

  def erase
    return if @won || @given[@selected]
    return if @grid[@selected] == 0 && @notes[@selected].empty?
    push_history
    @grid[@selected] = 0
    @notes[@selected] = []
  end

  def hint
    return if @won
    idx = @selected
    if @given[idx] || @grid[idx] == @solution[idx]
      idx = (0...81).find { |i| @grid[i] != @solution[i] }
      return if idx.nil?
    end
    push_history
    @selected = idx
    @grid[idx] = @solution[idx]
    @notes[idx] = []
    clear_peer_notes(idx, @grid[idx])
    check_win
  end

  def undo
    return if @won || @history.empty?
    @grid, @notes, @selected = @history.pop
  end

  def wrong?(idx)
    @grid[idx] != 0 && !@given[idx] && @grid[idx] != @solution[idx]
  end

  def conflict?(idx)
    v = @grid[idx]
    return false if v == 0
    @grid[idx] = 0
    ok = Sudoku.peers_ok?(@grid, idx, v)
    @grid[idx] = v
    !ok
  end

  def remaining(v)
    9 - @grid.count { |x| x == v }
  end

  private

  def push_history
    @history << [@grid.dup, @notes.map(&:dup), @selected]
    @history.shift if @history.size > 200
  end

  def clear_peer_notes(idx, v)
    r = idx / 9
    c = idx % 9
    81.times do |i|
      ri = i / 9
      ci = i % 9
      same = ri == r || ci == c || (ri / 3 == r / 3 && ci / 3 == c / 3)
      @notes[i].delete(v) if same
    end
  end

  def check_win
    @won = true if @grid == @solution
  end
end

# ---------- Drawing helpers ----------
def rect(x, y, w, h, colour, outline: nil, thickness: 1, roundness: 0.0)
  opts = { x: x, y: y, width: w, height: h, colour: colour }
  if outline
    opts[:outline] = outline
    opts[:thickness] = thickness
  end
  opts[:roundness] = roundness if roundness > 0
  Rectangle.new(**opts).draw
end

def text(str, x, y, size, colour)
  FONT.draw(str, x: x.to_i, y: y.to_i, size: size, colour: colour)
end

def text_centered(str, cx, cy, size, colour)
  m = FONT.measure(str, size: size)
  text(str, cx - m.x / 2, cy - m.y / 2, size, colour)
end

def inside?(pos, x, y, w, h)
  pos.x >= x && pos.x < x + w && pos.y >= y && pos.y < y + h
end

Button = Struct.new(:label, :x, :y, :w, :h, :action, :active, :size)

def format_time(t)
  s = t.to_i
  m = s / 60
  s %= 60
  "#{m < 10 ? '0' : ''}#{m}:#{s < 10 ? '0' : ''}#{s}"
end

# ---------- Main loop ----------
$game = Game.new

def buttons
  g = $game
  list = []
  y = 150
  bx = PANEL_X
  bw = 96
  DIFFICULTIES.keys.each_with_index do |d, i|
    list << Button.new(d, bx + i * (bw + 8), y, bw, 40, [:new, d], g.difficulty == d, 20)
  end
  y += 56
  list << Button.new("New Game", bx, y, 3 * bw + 16, 44, [:new, g.difficulty], false, 20)
  y += 70
  # Number pad 3x3
  pw = 96
  ph = 64
  9.times do |i|
    r = i / 3
    c = i % 3
    list << Button.new((i + 1).to_s, bx + c * (pw + 8), y + r * (ph + 8), pw, ph, [:num, i + 1], false, 36)
  end
  y += 3 * (ph + 8) + 8
  sw = (3 * bw + 16 - 16) / 3
  list << Button.new("Notes", bx, y, sw, 44, [:notes], g.notes_mode, 20)
  list << Button.new("Erase", bx + sw + 8, y, sw, 44, [:erase], false, 20)
  list << Button.new("Undo", bx + 2 * (sw + 8), y, sw, 44, [:undo], false, 20)
  y += 52
  list << Button.new("Hint", bx, y, 3 * bw + 16, 44, [:hint], false, 20)
  list
end

def perform(action)
  g = $game
  case action[0]
  when :new   then g.new_game(action[1])
  when :num   then g.input(action[1])
  when :notes then g.toggle_notes
  when :erase then g.erase
  when :undo  then g.undo
  when :hint  then g.hint
  end
end

DIGIT_KEYS = [
  [Key::ONE, Key::KP_1], [Key::TWO, Key::KP_2], [Key::THREE, Key::KP_3],
  [Key::FOUR, Key::KP_4], [Key::FIVE, Key::KP_5], [Key::SIX, Key::KP_6],
  [Key::SEVEN, Key::KP_7], [Key::EIGHT, Key::KP_8], [Key::NINE, Key::KP_9]
]

def handle_input(btns)
  g = $game
  mouse = Mouse.position

  if Mouse.pressed?(Mouse::LEFT)
    if g.won
      g.new_game
      return
    end
    if inside?(mouse, BOARD_X, BOARD_Y, BOARD, BOARD)
      c = ((mouse.x - BOARD_X) / CELL).to_i
      r = ((mouse.y - BOARD_Y) / CELL).to_i
      g.select(r * 9 + c)
    else
      btns.each do |b|
        perform(b.action) if inside?(mouse, b.x, b.y, b.w, b.h)
      end
    end
  end

  if g.won
    g.new_game if Key.pressed?(Key::ENTER) || Key.pressed?(Key::SPACE)
    return
  end

  g.move(-1, 0) if Key.pressed?(Key::UP) || Key.pressed?(Key::W)
  g.move(1, 0)  if Key.pressed?(Key::DOWN) || Key.pressed?(Key::S)
  g.move(0, -1) if Key.pressed?(Key::LEFT) || Key.pressed?(Key::A)
  g.move(0, 1)  if Key.pressed?(Key::RIGHT) || Key.pressed?(Key::D)

  DIGIT_KEYS.each_with_index do |keys, i|
    g.input(i + 1) if keys.any? { |k| Key.pressed?(k) }
  end

  g.erase if Key.pressed?(Key::BACKSPACE) || Key.pressed?(Key::DELETE) ||
             Key.pressed?(Key::ZERO) || Key.pressed?(Key::KP_0)
  g.toggle_notes if Key.pressed?(Key::N)
  g.hint if Key.pressed?(Key::H)
  g.undo if Key.pressed?(Key::U) || Key.pressed?(Key::Z)
end

def draw_board
  g = $game
  sel = g.selected
  sr = sel / 9
  sc = sel % 9
  sv = g.grid[sel]

  rect(BOARD_X, BOARD_Y, BOARD, BOARD, BOARD_BG)

  81.times do |i|
    r = i / 9
    c = i % 9
    x = BOARD_X + c * CELL
    y = BOARD_Y + r * CELL
    v = g.grid[i]

    bg = nil
    if r == sr || c == sc || (r / 3 == sr / 3 && c / 3 == sc / 3)
      bg = SEL_AREA
    end
    bg = SAME_NUM if sv != 0 && v == sv
    bg = CONFLICT_BG if g.conflict?(i) && !g.given[i]
    bg = SEL_CELL if i == sel
    rect(x, y, CELL, CELL, bg) if bg

    if v != 0
      colour = g.given[i] ? GIVEN_TXT : (g.wrong?(i) ? WRONG_TXT : USER_TXT)
      text_centered(v.to_s, x + CELL / 2, y + CELL / 2 + 2, 40, colour)
    else
      g.notes[i].each do |n|
        nr = (n - 1) / 3
        nc = (n - 1) % 3
        text_centered(n.to_s, x + 11 + nc * 21, y + 12 + nr * 20, 10, NOTE_TXT)
      end
    end
  end

  # Thin lines
  (1..8).each do |k|
    next if k % 3 == 0
    rect(BOARD_X + k * CELL, BOARD_Y, 1, BOARD, LINE_THIN)
    rect(BOARD_X, BOARD_Y + k * CELL, BOARD, 1, LINE_THIN)
  end
  # Thick lines
  (0..3).each do |k|
    rect(BOARD_X + k * 3 * CELL - 1, BOARD_Y - 1, 3, BOARD + 2, LINE_THICK)
    rect(BOARD_X - 1, BOARD_Y + k * 3 * CELL - 1, BOARD + 2, 3, LINE_THICK)
  end
end

def draw_panel(btns)
  g = $game
  mouse = Mouse.position
  text("SUDOKU", PANEL_X, 34, 40, GIVEN_TXT)
  text("Time  #{format_time(g.elapsed)}", PANEL_X, 92, 20, MUTED)
  text("Mistakes  #{g.mistakes}", PANEL_X + 160, 92, 20, g.mistakes > 0 ? WRONG_TXT : MUTED)

  btns.each do |b|
    hover = inside?(mouse, b.x, b.y, b.w, b.h)
    fill = b.active ? BTN_ACTIVE : (hover ? BTN_HOVER : BTN)
    rect(b.x, b.y, b.w, b.h, fill, outline: BTN_LINE, thickness: 1)
    tc = b.active ? BTN : GIVEN_TXT
    if b.action[0] == :num
      left = g.remaining(b.action[1])
      tc = Colour[200, 200, 205, 255] if left <= 0
      text_centered(b.label, b.x + b.w / 2, b.y + b.h / 2 - 4, b.size, tc)
      text_centered(left.to_s, b.x + b.w - 12, b.y + b.h - 12, 10, MUTED) if left > 0
    else
      text_centered(b.label, b.x + b.w / 2, b.y + b.h / 2, b.size, tc)
    end
  end

  text("Arrows: move   1-9: place   0/Backspace: erase", BOARD_X, BOARD_Y + BOARD + 10, 10, MUTED)
  text("N: notes   H: hint   U/Z: undo", BOARD_X + 360, BOARD_Y + BOARD + 10, 10, MUTED)
end

def draw_win
  g = $game
  rect(0, 0, WIDTH, HEIGHT, OVERLAY)
  bw = 420
  bh = 200
  bx = (WIDTH - bw) / 2
  by = (HEIGHT - bh) / 2
  rect(bx, by, bw, bh, BOARD_BG)
  text_centered("Solved!", WIDTH / 2, by + 50, 40, GIVEN_TXT)
  text_centered("#{g.difficulty}  -  #{format_time(g.elapsed)}  -  #{g.mistakes} mistakes",
                WIDTH / 2, by + 108, 20, MUTED)
  text_centered("Click for a new game", WIDTH / 2, by + 156, 20, USER_TXT)
end

def main
  $game.tick(Window.frame_time)
  btns = buttons
  handle_input(btns)

  Window.draw do
    Window.clear(colour: BG)
    draw_board
    draw_panel(btns)
    draw_win if $game.won
  end
end

if Taylor::Platform.browser?
  Browser.main_loop = "main"
else
  main until Window.close?
end

Window.close
