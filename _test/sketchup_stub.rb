# encoding: UTF-8
# Stub API SketchUp secukupnya untuk menguji chiisa_coil/main.rb dan
# dialog.rb di Ruby biasa (tanpa membuka SketchUp).
#
# Bukan tiruan sempurna: yang disediakan hanya bagian yang dipakai plugin
# (entities, group, edge, face, PolygonMesh, UI, menu, atribut model).
# Tujuannya menangkap kesalahan Ruby/API di jalur generate dan self test.

require 'set'

module Geom
  class Point3d
    attr_reader :x, :y, :z

    def initialize(x = 0.0, y = 0.0, z = 0.0)
      @x = x.to_f
      @y = y.to_f
      @z = z.to_f
    end

    def to_a
      [@x, @y, @z]
    end

    def inspect
      format('P(%.4f, %.4f, %.4f)', x, y, z)
    end
  end

  class PolygonMesh
    attr_reader :points, :polygons

    def initialize(count = 0, _count2 = 0)
      @points = []
      @polygons = []
    end

    def add_point(pt)
      @points << pt
      @points.length - 1
    end

    def add_polygon(*idx)
      @polygons << idx
    end
  end
end

module Sketchup
  class Edge
    attr_reader :va, :vb
    attr_accessor :smooth, :soft, :hidden

    def initialize(a, b)
      @va = a
      @vb = b
      @smooth = false
      @soft = false
      @hidden = false
    end
  end

  class Face
    attr_reader :points, :edges
    attr_accessor :material

    def initialize(points, edges)
      @points = points
      @edges = edges
    end

    def area
      # segitiga fan sederhana
      a = @points[0]
      total = 0.0
      i = 1
      while i < @points.length - 1
        b = @points[i]
        c = @points[i + 1]
        u = [b.x - a.x, b.y - a.y, b.z - a.z]
        v = [c.x - a.x, c.y - a.y, c.z - a.z]
        cx = u[1] * v[2] - u[2] * v[1]
        cy = u[2] * v[0] - u[0] * v[2]
        cz = u[0] * v[1] - u[1] * v[0]
        total += Math.sqrt(cx * cx + cy * cy + cz * cz) / 2.0
        i += 1
      end
      total
    end
  end

  class Bounds
    def initialize(points)
      if points.empty?
        @minx = @miny = @minz = 0.0
        @maxx = @maxy = @maxz = 0.0
      else
        xs = points.map(&:x)
        ys = points.map(&:y)
        zs = points.map(&:z)
        @minx, @maxx = xs.min, xs.max
        @miny, @maxy = ys.min, ys.max
        @minz, @maxz = zs.min, zs.max
      end
    end

    def width
      @maxx - @minx
    end

    def height
      @maxz - @minz
    end

    def depth
      @maxy - @miny
    end
  end

  # Kumpulan entitas: titik, edge, face. Titik & edge didedupe seperti
  # SketchUp menggabungkan geometri yang berimpit.
  class Entities
    attr_reader :store

    def initialize(store = nil)
      @store = store || Store.new
    end

    def grep(klass)
      case klass.to_s
      when 'Sketchup::Edge' then @store.edges
      when 'Sketchup::Face' then @store.faces
      else []
      end
    end

    def add_edges(points)
      out = []
      i = 0
      while i < points.length - 1
        out << @store.edge(points[i], points[i + 1])
        i += 1
      end
      out
    end

    def add_face(points)
      edges = []
      i = 0
      while i < points.length
        edges << @store.edge(points[i], points[(i + 1) % points.length])
        i += 1
      end
      face = Sketchup::Face.new(points, edges)
      @store.faces << face
      @store.reuse_faces(edges)
      face
    end

    def add_faces_from_mesh(mesh, _flags = 0)
      mesh.polygons.each do |poly|
        pts = poly.map { |i| mesh.points[i] }
        add_face(pts)
      end
      true
    end

    def add_group
      Group.new
    end

    def erase_entities(entity)
      @store.erase(entity)
      true
    end

    def count
      @store.edges.length + @store.faces.length
    end
  end

  class Store
    attr_reader :points, :edges, :faces

    def initialize
      @points = []
      @index = {}
      @edges = []
      @edge_index = {}
      @faces = []
    end

    def vertex(point)
      key = [point.x.round(6), point.y.round(6), point.z.round(6)]
      id = @index[key]
      return @points[id] if id
      @points << point
      @index[key] = @points.length - 1
      point
    end

    def edge(a, b)
      pa = vertex(a)
      pb = vertex(b)
      key = [pa.object_id, pb.object_id].sort
      e = @edge_index[key]
      return e if e
      e = Sketchup::Edge.new(pa, pb)
      @edges << e
      @edge_index[key] = e
      e
    end

    def reuse_faces(edges); end

    def erase(entity)
      @edges.delete(entity)
      @faces.delete(entity)
      @faces.reject! { |f| f.edges.include?(entity) } if entity.is_a?(Sketchup::Edge)
    end

    def all_points
      pts = []
      @edges.each { |e| pts << e.va << e.vb }
      pts
    end
  end

  class Group
    attr_reader :entities
    attr_accessor :name, :deleted

    def initialize
      @entities = Sketchup::Entities.new
      @name = ''
      @attrs = {}
      @deleted = false
    end

    def set_attribute(dict, key, value)
      @attrs[[dict, key]] = value
      true
    end

    def get_attribute(dict, key, default = nil)
      @attrs.fetch([dict, key], default)
    end

    def valid?
      !@deleted
    end

    def bounds
      Sketchup::Bounds.new(@entities.store.all_points)
    end

    # solid menurut definisi SketchUp: tiap edge dipakai tepat 2 face
    def manifold?
      faces = @entities.store.faces
      return false if faces.empty?
      used = Hash.new(0)
      faces.each do |f|
        f.edges.each { |e| used[e.object_id] += 1 }
      end
      used.each_value { |n| return false unless n == 2 }
      true
    end
  end

  class Selection
    def clear; true; end
    def add(_x); true; end
  end

  class Definitions
    def [](_name); nil; end
  end

  class Model
    attr_reader :entities, :selection, :definitions
    attr_accessor :active_entities
    attr_reader :operations

    def initialize
      @entities = Sketchup::Entities.new
      @selection = Sketchup::Selection.new
      @definitions = Sketchup::Definitions.new
      @active_entities = @entities
      @attrs = {}
      @operations = []
    end

    def start_operation(name, _disable = false)
      @operations << [:start, name]
      true
    end

    def commit_operation
      @operations << [:commit, nil]
      true
    end

    def abort_operation
      @operations << [:abort, nil]
      true
    end

    def set_attribute(dict, key, value)
      @attrs[[dict, key]] = value
    end

    def get_attribute(dict, key, default = nil)
      @attrs.fetch([dict, key], default)
    end

    def active_view
      nil
    end
  end

  class Extension
    attr_accessor :description, :version, :creator, :copyright
    attr_reader :name, :path

    def initialize(name, path)
      @name = name
      @path = path
    end
  end

  @model = Sketchup::Model.new
  @status_text = ''
  @messages = []

  class << self
    attr_accessor :model, :status_text
    attr_reader :messages

    def active_model
      @model
    end

    def register_extension(ext, do_load = true)
      @extensions ||= []
      @extensions << ext
      load(ext.path) if do_load && ext.path && File.exist?(ext.path)
      ext
    end

    def extensions
      @extensions ||= []
    end

    def version
      '99.0.0'
    end

    def status_text=(t)
      @status_text = t
    end
  end
end

module UI
  MESSAGEBOX = []

  class Command
    attr_accessor :tooltip, :status_bar_text, :menu_text,
                  :small_icon, :large_icon
    attr_reader :items

    def initialize(_name, &block); end
  end

  class Menu
    attr_reader :items

    def initialize
      @items = []
    end

    def add_item(cmd)
      @items << cmd
      cmd
    end

    def add_separator
      @items << :separator
    end

    def add_submenu(name)
      m = Menu.new
      @items << [name, m]
      m
    end
  end

  class Toolbar
    def initialize(_name); end
    def add_item(_c); true; end
    def restore; true; end
  end

  class HtmlDialog
    attr_reader :html, :scripts, :shown
    attr_accessor :visible

    def initialize(_opts = {}); end

    def set_html(html)
      @html = html
    end

    def add_action_callback(name, &block)
      (@callbacks ||= {})[name] = block
    end

    def callbacks
      @callbacks ||= {}
    end

    def show
      @shown = true
      @visible = true
    end

    def visible?
      @visible ? true : false
    end

    def center; true; end
    def bring_to_front; true; end
    def close; @visible = false; true; end

    def execute_script(js)
      (@scripts ||= []) << js
    end

    def scripts
      @scripts ||= []
    end

    STYLE_DIALOG = 1
  end

  class << self
    def messagebox(text, *_args)
      MESSAGEBOX << text.to_s
      1
    end

    def menu(_name = '')
      @menu ||= Menu.new
    end

    def start_timer(_sec, _repeat = false); true; end
  end
end

# helper global yang disediakan sketchup.rb
def file_loaded?(_path)
  $__loaded_files && $__loaded_files.include?(_path)
end

def file_loaded(_path)
  $__loaded_files ||= []
  $__loaded_files << _path
  true
end

# extensions.rb stub - tidak perlu apa pun
