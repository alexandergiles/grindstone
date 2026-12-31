# Grindstone v3.4 - stair, floors, ridge beam roof, piers, two baths, plumbing, electrical
# Desktop SketchUp: open a COPY of grindstone_v3.1_platform, then Extensions > Developer > Ruby Console:
#   load '/full/path/to/grindstone_cabin.rb'
# Units are inches. X = south to north, Y = east to west, Z = up, in the cabin's own axes.
# Old parts are hidden, nothing is deleted. One Undo reverses everything.

module GrindstoneV34
  WIDTH = 243.75
  LENGTH = 408.0
  F1 = 12.0            # first floor subfloor
  F2 = 125.0           # second floor subfloor
  RISERS = 14
  RISE = (F2 - F1) / RISERS
  RUN = 9.0
  NOSE = 1.0
  TOP_X = 147.25       # top riser, also north face of the opening header
  LAND_X = TOP_X + 6 * RUN
  BASE_X = LAND_X - 5 * RUN
  NORTH = 237.75       # drywall face of north wall
  LEG1 = [209.75, 245.75]
  LEG2 = [250.25, 286.25]
  STACK = [88.25, 294.0]
  HOLE = [147.25, 209.25, 286.75]
  RIDGE_BOT = 273.33

  class << self
    def run
      model = Sketchup.active_model
      shell = model.entities.grep(Sketchup::ComponentInstance).concat(model.entities.grep(Sketchup::Group))
      floor1 = shell.find { |i| i.definition.name == '1F' }
      raise 'Could not find the 1F group. Open the grindstone v3.1 model first.' unless floor1
      model.start_operation('Grindstone v3.4', true)
      begin
        hide_old(shell)
        @model = model
        @root = model.entities.add_group
        @root.name = 'Grindstone v3.4'
        foundation; framing; subfloor; side_walls; gables; walls; roof; sheathing; stair; fixtures; plumbing; electrical
        @root.transformation = floor1.transformation
        model.commit_operation
      rescue StandardError
        model.abort_operation
        raise
      end
      puts "Done: #{RISERS} risers at #{RISE.round(3)} in."
    end

    def hide_old(shell)
      drop = ['Stair options', 'Roof', 'Sheathing', 'Interior', '2F options', '4ff7cef3-9710-44a5-8993-b599cc959284']
      shell.each do |i|
        i.hidden = true if drop.include?(i.definition.name) || i.name.start_with?('Grindstone v3.')
        i.hidden = true if i.name == '1F bathroom' && i.definition.name == 'Group#14'
      end
    end

    def part(tag, name, color, alpha = 1.0)
      g = @root.entities.add_group
      g.name = name
      g.layer = @model.layers[tag] || @model.layers.add(tag)
      m = @model.materials["v3.4 #{tag}"] || @model.materials.add("v3.4 #{tag}")
      m.color = color
      m.alpha = alpha
      g.material = m
      g
    end

    def pt(x, y, z)
      Geom::Point3d.new(x, y, z)
    end

    def extrude(g, pts, dir, dist)
      f = g.entities.add_face(pts)
      f.reverse! if f.normal.dot(dir) < 0
      f.pushpull(dist)
    end

    def box(tag, name, color, x, y, z, alpha = 1.0)
      g = part(tag, name, color, alpha)
      extrude(g, [pt(x[0], y[0], z[0]), pt(x[1], y[0], z[0]), pt(x[1], y[1], z[0]), pt(x[0], y[1], z[0])],
              Geom::Vector3d.new(0, 0, 1), z[1] - z[0])
    end

    # xz outline, extruded west from y0 to y1
    def slab(tag, name, color, xz, y)
      g = part(tag, name, color)
      extrude(g, xz.map { |x, z| pt(x, y[0], z) }, Geom::Vector3d.new(0, 1, 0), y[1] - y[0])
    end

    def pipe(tag, name, color, a, b, dia)
      g = part(tag, name, color)
      p1 = pt(*a)
      v = p1.vector_to(pt(*b))
      f = g.entities.add_face(g.entities.add_circle(p1, v, dia / 2.0, 24))
      f.reverse! if f.normal.dot(v) < 0
      f.pushpull(v.length)
    end

    def ijoist(name, x, y, along)
      t = 'v3.4 2F framing'
      c = 'BurlyWood'
      z0 = 112.5
      z1 = 124.25
      box(t, name, c, x, y, [z0, z0 + 1.25])
      box(t, name, c, x, y, [z1 - 1.25, z1])
      web = 0.1875
      if along == :x
        m = (y[0] + y[1]) / 2.0
        box(t, name, c, x, [m - web, m + web], [z0 + 1.25, z1 - 1.25])
      else
        m = (x[0] + x[1]) / 2.0
        box(t, name, c, [m - web, m + web], y, [z0 + 1.25, z1 - 1.25])
      end
    end

    def framing
      t = 'v3.4 2F framing'
      z = [112.5, 124.25]
      box(t, 'rim S', 'BurlyWood', [0, 1.25], [0, LENGTH], z)
      box(t, 'rim N', 'BurlyWood', [WIDTH - 1.25, WIDTH], [0, LENGTH], z)
      box(t, 'rim E', 'BurlyWood', [1.25, WIDTH - 1.25], [0, 1.25], z)
      box(t, 'rim W', 'BurlyWood', [1.25, WIDTH - 1.25], [LENGTH - 1.25, LENGTH], z)
      centers = (1..25).map { |k| 16.0 * k } + [2.5, 205.5, 290.5, 405.5]
      centers.each do |c|
        cut = [224.0, 240.0, 256.0, 272.0].include?(c)
        ijoist(cut ? 'joist, cut at stair' : 'joist', [1.25, cut ? 142.25 : WIDTH - 1.25], [c - 1.25, c + 1.25], :x)
      end
      ijoist('header 1', [142.25, 144.75], [HOLE[1], HOLE[2]], :y)
      ijoist('header 2', [144.75, 147.25], [HOLE[1], HOLE[2]], :y)
      box(t, 'post E', 'BurlyWood', [143.0, 146.5], [205.25, 208.75], [F1, 112.5])
      box(t, 'post W', 'BurlyWood', [143.0, 146.5], [287.25, 290.75], [F1, 112.5])
    end

    def subfloor
      t = 'v3.4 2F subfloor'
      z = [124.25, F2]
      box(t, 'subfloor east', 'Tan', [0, WIDTH], [0, HOLE[1]], z)
      box(t, 'subfloor west', 'Tan', [0, WIDTH], [HOLE[2], LENGTH], z)
      box(t, 'subfloor south of stair', 'Tan', [0, HOLE[0]], [HOLE[1], HOLE[2]], z)
    end

    # underside of the 2x10 rafters at distance x from the south face
    def under(x)
      157.0 + [x, WIDTH - x].min
    end

    # wall across the cabin, trimmed under the rafters and ridge beam, with door openings
    def cross_wall(name, y, doors, head)
      top = RIDGE_BOT
      o = [[5.5, F2]]
      doors.each { |a, b| o.push([a, F2], [a, head], [b, head], [b, F2]) }
      o.push([238.25, F2], [238.25, under(238.25)], [WIDTH - (top - 157.0), top], [top - 157.0, top], [5.5, under(5.5)])
      slab('v3.4 2F walls', name, 'WhiteSmoke', o, y)
    end

    def walls
      t = 'v3.4 2F walls'
      c = 'WhiteSmoke'
      cross_wall('east bedrooms wall', [160.25, 164.75], [[73.1, 105.1], [136.85, 168.85]], 205.0)
      cross_wall('west bedroom wall, 2x6 for stack', [290.75, 297.25], [[95.15, 127.15]], 205.0)
      box(t, 'wall between east bedrooms', c, [120.0, 124.5], [5.5, 160.25], [F2, RIDGE_BOT])
      box(t, 'stair guard east', c, [142.75, 238.25], [204.75, 209.25], [F2, F2 + 36])
      box(t, 'stair guard south', c, [142.75, 147.25], [209.25, 250.25], [F2, F2 + 36])
      slab(t, 'upper bath east wall', c, [[30.0, F2], [94.5, F2], [94.5, under(94.5)], [30.0, under(30.0)]], [200.75, 205.25])
      box(t, 'upper bath knee wall', c, [30.0, 34.5], [205.25, 290.75], [F2, under(30.0)])
      wall_y(t, 'upper bath hall wall', c, [90.0, 94.5], [205.25, 290.75], [F2, under(90.0)], [[242.0, 272.0, 205.0]])
      t = 'v3.4 1F walls'
      z = [F1, 112.5]
      box(t, 'bath east wall', c, [5.5, 91.5], [278.5, 283.0], z)
      wall_y(t, 'wet wall 2x6', c, [85.0, 91.5], [283.0, 402.5], z, [[315.25, 345.25, 94.5]])
      wall_y(t, 'hall north wall', c, [128.5, 133.0], [286.75, 402.5], z, [[330.0, 362.0, 94.5]])
      box(t, 'utility east wall', c, [133.0, 238.25], [286.75, 291.25], z)
    end

    # wall running east-west with door openings [y0, y1, head]
    def wall_y(tag, name, color, x, y, z, doors)
      from = y[0]
      doors.each do |a, b, head|
        box(tag, name, color, x, [from, a], z)
        box(tag, name, color, x, [a, b], [head, z[1]])
        from = b
      end
      box(tag, name, color, x, [from, y[1]], z)
    end

    # existing second floor side walls, redrawn so the old options group can stay hidden
    def side_walls
      t = 'v3.4 2F framing'
      c = 'BurlyWood'
      [[0.0, 5.5], [WIDTH - 5.5, WIDTH]].each do |x|
        [[F2, 126.5], [157.5, 159.0], [159.0, 160.5]].each { |z| box(t, 'side wall plate', c, x, [0, LENGTH], z) }
        ((1..25).map { |k| 16.0 * k } + [0.75, 407.25]).each { |y| box(t, 'side wall stud', c, x, [y - 0.75, y + 0.75], [126.5, 157.5]) }
      end
    end

    GABLES = { east: [[0.0, 5.5], [[64.75, 95.25], [148.5, 179.0]]], west: [[402.5, 408.0], [[80.75, 111.75], [128.25, 159.25]]] }.freeze
    SILL = 154.0
    HEAD = 205.0

    def gables
      t = 'v3.4 2F framing'
      c = 'BurlyWood'
      GABLES.each do |side, (y, wins)|
        box(t, "#{side} gable plate", c, [5.5, 238.25], y, [F2, 126.5])
        box(t, "#{side} ridge post", c, [119.25, 124.5], y, [126.5, RIDGE_BOT])
        kings = wins.flat_map { |a, b| [a - 2.25, b + 2.25] }
        jacks = wins.flat_map { |a, b| [a - 0.75, b + 0.75] }
        jacks.each { |x| box(t, "#{side} jack stud", c, [x - 0.75, x + 0.75], y, [126.5, HEAD]) }
        grid = (1..14).map { |k| 16.0 * k }.reject { |x| (x - 121.875).abs < 3.4 || (kings + jacks).any? { |k| (k - x).abs < 1.5 } }
        (grid + kings + [6.25, 237.5]).each do |x|
          w = wins.find { |a, b| x > a && x < b }
          top = [under(x) - 1.5, RIDGE_BOT].min
          if w
            box(t, "#{side} cripple", c, [x - 0.75, x + 0.75], y, [126.5, SILL - 1.5])
            box(t, "#{side} cripple", c, [x - 0.75, x + 0.75], y, [HEAD + 7.25, top]) if top > HEAD + 8
          else
            box(t, "#{side} stud", c, [x - 0.75, x + 0.75], y, [126.5, top])
          end
        end
        wins.each do |a, b|
          box(t, "#{side} sill", c, [a, b], y, [SILL - 1.5, SILL])
          box(t, "#{side} header", c, [a - 1.5, b + 1.5], y, [HEAD, HEAD + 7.25])
        end
      end
    end

    def roof
      t = 'v3.4 Roof framing'
      c = 'BurlyWood'
      ys = (1..25).map { |k| 16.0 * k } + [0.75, 407.25]
      half = [[-10.0, 147.0], [0.0, 157.0], [0.0, 160.5], [3.5, 160.5], [119.25, 276.25], [119.25, 289.33], [-10.0, 160.08]]
      ys.each do |y|
        slab(t, '2x10 rafter S', c, half, [y - 0.75, y + 0.75])
        slab(t, '2x10 rafter N', c, half.map { |x, z| [WIDTH - x, z] }.reverse, [y - 0.75, y + 0.75])
      end
      box(t, 'ridge beam, 3-ply 1-3/4 x 16 LVL', 'Peru', [119.25, 124.5], [0.0, LENGTH], [RIDGE_BOT, 289.33])
      box(t, 'ridge post, second floor', 'Peru', [119.25, 124.5], [159.875, 165.125], [F2, RIDGE_BOT])
      box(t, 'ridge post, first floor', 'Peru', [119.25, 124.5], [159.875, 165.125], [F1, 112.5])
      t = 'v3.4 Roof surface'
      deck = [[-11.5, 158.58], [121.875, 291.96], [121.875, 293.02], [-11.5, 159.64]]
      slab(t, 'roof S', 'FireBrick', deck, [-12.0, 420.0])
      slab(t, 'roof N', 'FireBrick', deck.map { |x, z| [WIDTH - x, z] }.reverse, [-12.0, 420.0])
      [[-11.5, -10.0], [WIDTH + 10.0, WIDTH + 11.5]].each { |x| box(t, 'fascia', 'WhiteSmoke', x, [-12.0, 420.0], [147.0, 158.5]) }
    end

    # openings: [from, to, sill, head]
    SOUTH = [[53.25, 114.25, 41.0, 92.0], [197.25, 244.75, 56.0, 92.0], [325.25, 356.25, 41.0, 92.0]].freeze
    NORTH_W = [[69.25, 100.25, 41.0, 92.0], [325.25, 356.25, 41.0, 92.0]].freeze
    EAST = [[35.75, 73.75, 13.5, 94.5], [132.25, 205.75, 36.0, 103.0]].freeze
    WEST = [[94.5, 126.5, 13.5, 94.5], [158.75, 189.75, 41.0, 92.0]].freeze

    def strips(openings, from, to)
      ([from, to] + openings.flat_map { |o| [o[0], o[1]] }).uniq.sort.each_cons(2) do |a, b|
        cuts = openings.select { |o| o[0] <= a && o[1] >= b }.sort_by { |o| o[2] }
        yield a, b, cuts
      end
    end

    def sheathing
      t = 'v3.4 Sheathing'
      c = 'CadetBlue'
      [[[-0.5, 0.0], SOUTH], [[WIDTH, WIDTH + 0.5], NORTH_W]].each do |x, op|
        strips(op, 0.0, LENGTH) do |a, b, cuts|
          z = 0.0
          cuts.each { |o| box(t, 'side sheathing', c, x, [a, b], [z, o[2]]); z = o[3] }
          box(t, 'side sheathing', c, x, [a, b], [z, 160.5])
        end
      end
      [[[-0.5, 0.0], EAST, :east], [[LENGTH, LENGTH + 0.5], WEST, :west]].each do |y, op, side|
        all = op + GABLES[side][1].map { |a, b| [a, b, SILL, HEAD] } + [[121.875, 121.875, 0, 0]]
        strips(all, 0.0, WIDTH) do |a, b, cuts|
          z = 0.0
          cuts.each { |o| box(t, 'gable sheathing', c, [a, b], y, [z, o[2]]); z = o[3] }
          slab(t, 'gable sheathing', c, [[a, z], [b, z], [b, under(b) + 13.08], [a, under(a) + 13.08]], y)
        end
      end
    end

    PIERS_Y = [6.0, 85.2, 164.4, 243.6, 322.8, 402.0].freeze
    CENTER_Y = [6.0, 84.0, 162.5, 243.0, 323.0, 402.0].freeze
    GRADE = -36.0

    def foundation
      t = 'v3.4 Foundation'
      [2.25, 121.875, WIDTH - 2.25].each_with_index do |x, i|
        box(t, 'beam, 3-ply 2x12 treated', 'DarkKhaki', [x - 2.25, x + 2.25], [0, LENGTH], [-11.25, 0.0])
        (i == 1 ? CENTER_Y : PIERS_Y).each do |y|
          size = i == 1 ? (y == 162.5 ? 42.0 : 28.0) : 32.0
          pipe(t, 'pier, 16 in concrete', 'DarkGray', [x, y, GRADE - 36.0], [x, y, -11.25], 16.0)
          box(t, 'footing', 'DarkGray', [x - size / 2, x + size / 2], [y - size / 2, y + size / 2], [GRADE - 48.0, GRADE - 36.0])
        end
      end
      [[-1, 0.0, 54.75], [1, LENGTH, 120.5]].each do |d, y, x|
        far = y + d * 48.0
        box(t, 'entry landing', 'Peru', [x - 30, x + 30], [y, far].sort, [9.0, 11.0])
        (1..5).each do |k|
          box(t, 'entry step', 'Peru', [x - 24, x + 24], [far + d * 11.0 * (k - 1), far + d * 11.0 * k].sort, [11.0 - 7.8 * k - 1.5, 11.0 - 7.8 * k])
        end
      end
    end

    def flight(name, y, x0, dir, z0, n)
      t = 'v3.4 Stair'
      saw = [[x0, z0]]
      (1..n).each do |i|
        top = z0 + RISE * i - 1.0
        a = x0 + dir * RUN * (i - 1)
        b = x0 + dir * RUN * i
        saw.push([a, top], [b, top])
        box(t, "#{name} tread #{i}", 'Peru', [a - dir * NOSE, b].sort, y, [top, top + 1.0])
      end
      xe = x0 + dir * RUN * n
      saw.push([xe, z0 + RISE * n - 13.0], [x0 + dir * RUN, z0]) if z0 <= F1
      saw.push([xe, z0 + RISE * n - 13.0], [x0, z0 - 7.0]) if z0 > F1
      [y[0], (y[0] + y[1]) / 2.0 - 0.75, y[1] - 1.5].each { |s| slab(t, "#{name} stringer", 'BurlyWood', saw, [s, s + 1.5]) }
    end

    def stair
      t = 'v3.4 Stair'
      a = F1 + 6 * RISE
      b = F1 + 7 * RISE
      flight('lower', LEG1, BASE_X, 1, F1, 5)
      box(t, 'landing A', 'Peru', [LAND_X - NOSE, NORTH], [LEG1[0], LEG2[0]], [a - 1, a])
      box(t, 'landing A frame', 'BurlyWood', [LAND_X, NORTH], [LEG1[0], LEG2[0]], [a - 8.25, a - 1])
      box(t, 'landing B', 'Peru', [LAND_X, NORTH], [LEG2[0] - NOSE, LEG2[1]], [b - 1, b])
      box(t, 'landing B frame', 'BurlyWood', [LAND_X, NORTH], LEG2, [b - 8.25, b - 1])
      flight('upper', LEG2, LAND_X, -1, b, 6)
      slab(t, 'center wall', 'WhiteSmoke',
           [[TOP_X, F1], [LAND_X, F1], [LAND_X, b + RISE + 36], [TOP_X, F2 + 36]], [LEG1[1], LEG2[0]])
      slab(t, 'outer guard wall', 'WhiteSmoke',
           [[BASE_X, F1], [NORTH, F1], [NORTH, a + 36], [LAND_X, a + 36], [BASE_X, F1 + RISE + 36]], [205.25, LEG1[0]])
    end

    def fixtures
      t = 'v3.4 Fixtures'
      w = 'White'
      z = F1 + 0.5
      u = F2 + 0.5
      box(t, 'shower 60x32', w, [6.0, 66.0], [283.0, 315.0], [z, z + 4])
      box(t, 'toilet', w, [56.0, 84.5], [366.5, 385.5], [z, z + 16])
      box(t, 'vanity 30', w, [18.0, 48.0], [381.0, 402.0], [z, z + 34])
      box(t, 'counter', 'Tan', [6.0, 31.0], [149.0, 179.0], [z, z + 36])
      box(t, 'dishwasher', w, [6.0, 31.0], [179.0, 203.0], [z, z + 36])
      box(t, 'sink base 36', 'Tan', [6.0, 31.0], [203.0, 239.0], [z, z + 36])
      box(t, 'refrigerator', w, [6.0, 36.0], [242.0, 277.0], [z, z + 70])
      box(t, 'range 30', 'Silver', [6.0, 31.0], [119.0, 149.0], [z, z + 36])
      box(t, 'water heater', w, [212.0, 234.0], [376.0, 398.0], [z, z + 62])
      box(t, 'washer/dryer stack', w, [206.0, 236.0], [294.0, 322.0], [z, z + 75])
      box(t, 'upper shower 42x36', w, [48.0, 90.0], [205.25, 241.25], [u, u + 4])
      box(t, 'upper toilet', w, [64.5, 83.5], [262.25, 290.25], [u, u + 16])
      box(t, 'upper vanity', w, [35.0, 52.0], [246.0, 276.0], [u, u + 34])
    end

    def plumbing
      t = 'v3.4 Plumbing'
      c = 'MediumSeaGreen'
      sx, sy = STACK
      up = 216.0
      grade = 0.25 / 12
      m = ->(y) { -3.0 - (y - up) * grade }
      pipe(t, 'main 3 in, straight', c, [sx, up, m.call(up)], [sx, 432.0, m.call(432.0)], 3.5)
      pipe(t, 'stack 3 in, straight to roof', c, [sx, sy, m.call(sy)], [sx, sy, 284.0], 3.5)
      pipe(t, 'kitchen branch 2 in', c, [16.0, up, 4.5], [sx, up, 3.0], 2.375)
      pipe(t, 'kitchen drop', c, [sx, up, 3.0], [sx, up, m.call(up)], 2.375)
      pipe(t, 'kitchen riser', c, [16.0, up, 4.5], [16.0, up, 30.0], 2.375)
      pipe(t, 'toilet drop 3 in', c, [73.0, 376.0, 12.0], [73.0, 376.0, 4.0], 3.5)
      pipe(t, 'toilet branch 3 in', c, [73.0, 376.0, 4.0], [sx, 376.0, 3.7], 3.5)
      pipe(t, 'toilet drop to main', c, [sx, 376.0, 3.7], [sx, 376.0, m.call(376.0)], 3.5)
      pipe(t, 'shower branch 2 in', c, [36.0, 299.0, 5.5], [84.0, 299.0, 4.5], 2.375)
      pipe(t, 'shower to stack', c, [84.0, 299.0, 4.5], [sx, sy, 4.3], 2.375)
      pipe(t, 'vanity branch 2 in', c, [33.0, 392.0, 5.5], [sx, 392.0, 4.4], 2.375)
      pipe(t, 'vanity drop', c, [sx, 392.0, 4.4], [sx, 392.0, m.call(392.0)], 2.375)
      pipe(t, 'laundry branch 2 in', c, [214.0, 311.0, 6.5], [sx, 311.0, 3.9], 2.375)
      pipe(t, 'laundry drop', c, [sx, 311.0, 3.9], [sx, 311.0, m.call(311.0)], 2.375)
      pipe(t, 'bath vent riser 2 in', c, [sx, 376.0, 3.7], [sx, 376.0, 119.3], 2.375)
      pipe(t, 'bath vent run 2 in', c, [sx, 376.0, 119.3], [77.0, 376.0, 119.4], 2.375)
      pipe(t, 'bath vent run in second floor joists 2 in', c, [77.0, 376.0, 119.4], [77.0, sy, 120.0], 2.375)
      pipe(t, 'bath vent rise in bedroom wall 2 in', c, [77.0, sy, 120.0], [77.0, sy, 170.0], 2.375)
      pipe(t, 'bath vent to stack 2 in', c, [77.0, sy, 170.0], [sx, sy, 170.5], 2.375)
      pipe(t, 'upper vanity run 2 in', c, [44.0, 264.0, 120.0], [83.0, 264.0, 119.0], 2.375)
      pipe(t, 'upper toilet drop 3 in', c, [74.0, 278.25, 125.0], [74.0, 278.25, 119.0], 3.5)
      pipe(t, 'upper toilet run 3 in', c, [74.0, 278.25, 119.0], [sx, 278.25, 118.7], 3.5)
      pipe(t, 'upper toilet to stack 3 in', c, [sx, 278.25, 118.7], [sx, sy, 118.4], 3.5)
      pipe(t, 'upper shower run 2 in', c, [69.0, 216.0, 120.3], [83.0, 216.0, 120.0], 2.375)
      pipe(t, 'upper shower to stack 2 in', c, [83.0, 216.0, 120.0], [83.0, sy, 118.4], 2.375)
      pipe(t, 'upper shower tie 2 in', c, [83.0, sy, 118.4], [sx, sy, 118.2], 2.375)
      pipe(t, 'toilet flange', 'SteelBlue', [73.0, 376.0, 12.0], [73.0, 376.0, 12.5], 7.0)
      pipe(t, 'upper toilet flange', 'SteelBlue', [74.0, 278.25, 125.0], [74.0, 278.25, 125.5], 7.0)
      s = 'v3.4 Water supply'
      pipe(s, 'cold trunk 3/4 PEX', 'RoyalBlue', [200.0, 392.0, 6.0], [92.0, 392.0, 6.0], 0.875)
      pipe(s, 'hot trunk 3/4 PEX', 'Tomato', [200.0, 389.0, 6.0], [92.0, 389.0, 6.0], 0.875)
    end

    # device: [x, y, height above floor, floor, kind, circuit]
    DEVICES = [
      [8, 134, 6, 1, 'H', 1],
      [223, 374, 58, 1, 'E', 2],
      [200, 413, 30, 1, 'E', 3],
      [9, 341, 5, 1, 'E', 4],
      [235, 330, 5, 1, 'E', 4],
      [236, 314, 40, 1, 'H', 5],
      [200, 399, 48, 1, 'E', 6],
      [8, 206, 20, 1, 'G', 7],
      [8, 262, 40, 1, 'G', 8],
      [8, 146, 72, 1, 'G', 9],
      [8, 164, 44, 1, 'G', 10],
      [60, 277, 44, 1, 'G', 11],
      [8, 192, 44, 1, 'G', 11],
      [236, 300, 40, 1, 'G', 12],
      [52, 401, 44, 1, 'G', 13],
      [236, 190, 16, 1, 'R', 15],
      [236, 120, 16, 1, 'R', 15],
      [236, 40, 16, 1, 'R', 15],
      [222, 6, 16, 1, 'R', 15],
      [92, 6, 16, 1, 'R', 15],
      [20, 6, 16, 1, 'R', 15],
      [8, 30, 16, 1, 'R', 15],
      [8, 105, 16, 1, 'R', 15],
      [200, 203, 16, 1, 'R', 15],
      [84, 366, -8, 1, 'E', 20],
      [130, 410, 30, 1, 'W', 21],
      [54, -2, 30, 1, 'W', 21],
      [48, 413, 30, 1, 'E', 22],
      [104, 413, 30, 1, 'E', 23],
      [127, 306, 16, 1, 'R', 25],
      [180, 293, 16, 1, 'R', 25],
      [236, 345, 44, 1, 'G', 25],
      [36, 272, 42, 2, 'G', 14],
      [37, 285, 8, 2, 'E', 4],
      [236, 330, 5, 2, 'E', 4],
      [126, 90, 16, 2, 'R', 16],
      [118, 90, 16, 2, 'R', 16],
      [40, 158, 16, 2, 'R', 16],
      [10, 80, 16, 2, 'R', 16],
      [40, 6, 16, 2, 'R', 16],
      [108, 6, 16, 2, 'R', 16],
      [138, 6, 16, 2, 'R', 16],
      [205, 6, 16, 2, 'R', 16],
      [234, 80, 16, 2, 'R', 16],
      [205, 158, 16, 2, 'R', 16],
      [97, 225, 16, 2, 'R', 17],
      [40, 299, 16, 2, 'R', 17],
      [10, 350, 16, 2, 'R', 17],
      [70, 401, 16, 2, 'R', 17],
      [170, 401, 16, 2, 'R', 17],
      [234, 350, 16, 2, 'R', 17],
      [170, 299, 16, 2, 'R', 17]
    ].freeze
    ALARMS = [[60, 80, 2], [180, 110, 2], [122, 372, 2], [124, 252, 2], [118, 240, 1]].freeze
    LIGHTS = [[70, 80, 1], [180, 80, 1], [80, 190, 1], [30, 221, 1], [110, 350, 1], [50, 342, 1], [190, 345, 1], [200, 250, 1], [80, -6, 1], [134, 414, 1], [75, 90, 2], [180, 90, 2], [72, 250, 2], [118, 215, 2], [90, 350, 2], [170, 350, 2]].freeze
    # cable route: [circuit, [x, y], [x, y], ...] in the second floor joists
    ROUTES = [
      [1, [91.0, 305.0], [111.0, 305.0], [111.0, 262.0], [52.0, 262.0], [52.0, 134.0], [8.0, 134.0]],
      [2, [91.0, 305.0], [105.0, 305.0], [105.0, 366.0], [223.0, 366.0], [223.0, 374.0]],
      [3, [91.0, 305.0], [100.0, 305.0], [100.0, 374.0], [190.0, 374.0], [190.0, 406.0], [200.0, 406.0], [200.0, 413.0]],
      [4, [91.0, 305.0], [95.0, 305.0], [95.0, 362.0], [78.0, 362.0], [78.0, 341.0], [9.0, 341.0]],
      [4, [95.0, 362.0], [235.0, 362.0], [235.0, 330.0]],
      [4, [78.0, 341.0], [80.0, 341.0], [80.0, 306.0], [54.0, 306.0], [54.0, 285.0], [37.0, 285.0]],
      [4, [95.0, 362.0], [95.0, 340.0], [231.0, 340.0], [231.0, 330.0], [236.0, 330.0]],
      [5, [91.0, 305.0], [107.5, 305.0], [107.5, 328.0], [142.0, 328.0], [142.0, 314.0], [236.0, 314.0]],
      [6, [91.0, 305.0], [102.5, 305.0], [102.5, 370.0], [200.0, 370.0], [200.0, 399.0]],
      [7, [91.0, 305.0], [103.2, 305.0], [103.2, 269.8], [42.4, 269.8], [42.4, 206.0], [8.0, 206.0]],
      [8, [91.0, 305.0], [98.0, 305.0], [98.0, 275.0], [36.0, 275.0], [36.0, 262.0], [8.0, 262.0]],
      [9, [91.0, 305.0], [108.4, 305.0], [108.4, 264.6], [48.8, 264.6], [48.8, 146.0], [8.0, 146.0]],
      [10, [91.0, 305.0], [105.8, 305.0], [105.8, 267.2], [45.6, 267.2], [45.6, 164.0], [8.0, 164.0]],
      [11, [91.0, 305.0], [100.6, 305.0], [100.6, 277.0], [60.0, 277.0]],
      [11, [60.0, 277.0], [39.2, 277.0], [39.2, 192.0], [8.0, 192.0]],
      [12, [91.0, 305.0], [110.0, 305.0], [110.0, 325.0], [139.0, 325.0], [139.0, 299.0], [228.0, 299.0], [228.0, 300.0], [236.0, 300.0]],
      [13, [91.0, 305.0], [91.0, 318.0], [82.0, 318.0], [82.0, 398.0], [52.0, 398.0], [52.0, 401.0]],
      [14, [91.0, 305.0], [94.0, 305.0], [94.0, 302.0], [58.0, 302.0], [58.0, 272.0], [36.0, 272.0]],
      [15, [91.0, 305.0], [115.0, 305.0], [115.0, 200.0], [231.0, 200.0], [231.0, 190.0], [236.0, 190.0]],
      [15, [231.0, 190.0], [231.0, 120.0], [236.0, 120.0]],
      [15, [231.0, 120.0], [231.0, 40.0], [236.0, 40.0]],
      [15, [231.0, 40.0], [231.0, 11.0], [222.0, 11.0], [222.0, 6.0]],
      [15, [222.0, 11.0], [92.0, 11.0], [92.0, 6.0]],
      [15, [92.0, 11.0], [20.0, 11.0], [20.0, 6.0]],
      [15, [20.0, 11.0], [13.0, 11.0], [13.0, 30.0], [8.0, 30.0]],
      [15, [13.0, 30.0], [13.0, 105.0], [8.0, 105.0]],
      [15, [200.0, 200.0], [200.0, 203.0]],
      [16, [91.0, 305.0], [112.0, 305.0], [112.0, 174.0], [122.0, 174.0], [122.0, 90.0], [126.0, 90.0]],
      [16, [122.0, 90.0], [118.0, 90.0]],
      [16, [112.0, 174.0], [112.0, 168.0], [40.0, 168.0], [40.0, 158.0]],
      [16, [40.0, 158.0], [15.0, 158.0], [15.0, 80.0], [10.0, 80.0]],
      [16, [15.0, 80.0], [15.0, 11.0], [40.0, 11.0], [40.0, 6.0]],
      [16, [40.0, 11.0], [108.0, 11.0], [108.0, 6.0]],
      [16, [108.0, 11.0], [138.0, 11.0], [138.0, 6.0]],
      [16, [138.0, 11.0], [205.0, 11.0], [205.0, 6.0]],
      [16, [205.0, 11.0], [229.0, 11.0], [229.0, 80.0], [234.0, 80.0]],
      [16, [229.0, 80.0], [229.0, 154.0], [205.0, 154.0], [205.0, 158.0]],
      [17, [91.0, 305.0], [104.0, 305.0], [104.0, 225.0], [97.0, 225.0]],
      [17, [91.0, 305.0], [91.0, 309.0], [40.0, 309.0], [40.0, 299.0]],
      [17, [40.0, 309.0], [15.0, 309.0], [15.0, 350.0], [10.0, 350.0]],
      [17, [15.0, 350.0], [15.0, 396.0], [70.0, 396.0], [70.0, 401.0]],
      [17, [70.0, 396.0], [170.0, 396.0], [170.0, 401.0]],
      [17, [170.0, 396.0], [229.0, 396.0], [229.0, 350.0], [234.0, 350.0]],
      [17, [229.0, 350.0], [229.0, 304.0], [170.0, 304.0], [170.0, 299.0]],
      [20, [91.0, 305.0], [91.0, 322.0], [84.0, 322.0], [84.0, 366.0]],
      [21, [91.0, 305.0], [118.0, 305.0], [118.0, 404.0], [130.0, 404.0], [130.0, 410.0]],
      [21, [118.0, 305.0], [118.0, 196.0], [118.0, 16.0], [54.0, 16.0], [54.0, -2.0]],
      [22, [91.0, 305.0], [91.0, 326.0], [79.0, 326.0], [79.0, 404.0], [48.0, 404.0], [48.0, 413.0]],
      [23, [91.0, 305.0], [97.5, 305.0], [97.5, 378.0], [104.0, 378.0], [104.0, 413.0]],
      [25, [91.0, 305.0], [121.0, 305.0], [127.0, 305.0], [127.0, 306.0]],
      [25, [127.0, 306.0], [136.0, 306.0], [136.0, 296.0], [180.0, 296.0], [180.0, 293.0]],
      [25, [180.0, 296.0], [231.0, 296.0], [231.0, 345.0], [236.0, 345.0]]
    ].freeze

    def electrical
      t = 'v3.4 Electrical'
      box(t, '200A panel, faces hall', 'Gray', [87.75, 91.5], [297.75, 312.25], [42.0, 82.0])
      box(t, 'meter and 200A outdoor disconnect', 'Gray', [70.0, 82.0], [408.5, 414.0], [36.0, 72.0])
      DEVICES.each do |x, y, z, f, k, c|
        b = (f == 1 ? F1 : F2) + z
        h = k == 'E' || k == 'H' ? 3.0 : 2.2
        box(t, "circuit #{c}", k == 'E' || k == 'H' ? 'DarkOrange' : 'Orange', [x - 1.5, x + 1.5], [y - 1.5, y + 1.5], [b - h, b + h])
      end
      ALARMS.each do |x, y, f|
        b = f == 1 ? 110.5 : [under(x), RIDGE_BOT].min - 4
        box(t, 'smoke and CO alarm', 'Red', [x - 3, x + 3], [y - 3, y + 3], [b, b + 1.5])
      end
      LIGHTS.each do |x, y, f|
        next if y < 0 || y > LENGTH
        b = f == 1 ? 111.0 : [under(x), RIDGE_BOT].min - 3
        box(t, 'light', 'LightYellow', [x - 3, x + 3], [y - 3, y + 3], [b, b + 1.2])
      end
      w = 'v3.4 Wiring'
      top = 115.0
      pipe(w, 'home runs, panel to joists', 'Orange', [89.6, 305.0, 82.0], [89.6, 305.0, top], 3.0)
      feeder = [[76.0, 411.0, 54.0], [76.0, 405.0, 54.0], [76.0, 405.0, top], [93.0, 405.0, top], [93.0, 308.0, top], [90.0, 308.0, top], [90.0, 308.0, 82.0]]
      feeder.each_cons(2) { |a, b| pipe(w, 'service feeder, 4-wire SER cable', 'DimGray', a, b, 1.6) }
      ROUTES.each do |c, *pts|
        pts.each_cons(2) do |a, b|
          pipe(w, "cable, circuit #{c}", 'Orange', [a[0], a[1], top], [b[0], b[1], top], 0.8) unless a == b
        end
      end
      DEVICES.each do |x, y, z, fl, _k, c|
        b = (fl == 1 ? F1 : F2) + z
        pipe(w, "cable drop, circuit #{c}", 'Orange', [x, y, top], [x, y, b], 0.8)
      end
      box('v3.4 Panel clearance', 'keep clear 30 x 36 x 78', 'Gold', [91.5, 127.5], [290.0, 320.0], [F1, F1 + 78], 0.25)
    end
  end
end

GrindstoneV34.run
