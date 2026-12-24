# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Where the app's windows were left (Design Q8): the position and size
# of each when it last closed, so it opens there again. Kept in gloo's
# config folder, next to the app's settings files, by the window's path:
#
#   # ~/gloo/config/scriptorium.windows.gloo
#   windows [can] :
#     info [can] :
#       x [int] : 200
#       y [int] : 120
#       width [int] : 400
#       height [int] : 300
#
# Read once, as the desktop starts, and written as each window closes
# (quitting closes them all). An app with no code remembers nothing. In
# Test mode the file is in gloo's tmp folder, so running an app's tests
# doesn't change where its windows really were.
#
# A place is a hash of x, y, width and height, in the toolkit's screen
# coordinates; so is a display (the part of a screen windows can use).
#

class DesktopPlaces

  KIND = 'windows'.freeze
  KEYS = %i[x y width height].freeze
  HEADER = "# Where the app's windows were left. Written by gloo-desktop.\n".freeze
  NOT_SAVED_WARN = 'The window positions were not saved in %s: %s.'.freeze

  # The strip along a window's top that you drag it by, and how much of
  # its width has to be on a display to be able to.
  TITLE_BAR_HEIGHT = 28
  GRAB_WIDTH = 80

  #
  # Read the places of the app (the [desktop]), if it has a code.
  #
  def initialize( engine, code )
    @engine = engine
    @settings = Gloo::App::AppSettings.new( engine, code ) unless code.to_s.strip.empty?
    @places = {}
    load_places
  end

  #
  # The file, or nil if the app has no code.
  #
  def file
    return nil unless @settings

    path = @settings.file( KIND )
    return path unless @engine.mode == Gloo::App::Mode::TEST

    return File.join( @engine.settings.tmp_path, File.basename( path ) )
  end

  #
  # Where the window with this path was left, on one of the displays,
  # or nil if that isn't known.
  #
  def find( path, displays )
    place = @places[ path ]
    return place && DesktopPlaces.on_display( place, displays )
  end

  #
  # Remember where the window with this path was left. The file is
  # written only when that's changed.
  #
  def remember( path, place )
    return if @settings.nil? || @places[ path ] == place

    @places[ path ] = place
    save
  end

  #
  # The place, if the window could be reached there: its title bar is on
  # a display, and it's no bigger than that display. Otherwise (a
  # monitor was unplugged) it's moved onto the display it's mostly on,
  # or the main one, and made to fit. With no displays, as it is.
  #
  def self.on_display( place, displays )
    return place if displays.empty?

    display = displays.find { |d| title_bar_on?( place, d ) }
    return place if display && place[ :width ] <= display[ :width ] && place[ :height ] <= display[ :height ]

    return fit( place, display || nearest( place, displays ) )
  end

  #
  # Is enough of the title bar on the display to drag the window by?
  #
  def self.title_bar_on?( place, display )
    bar = place.merge( height: TITLE_BAR_HEIGHT )
    wide, high = overlap( bar, display )
    return wide >= [ GRAB_WIDTH, place[ :width ] ].min && high >= TITLE_BAR_HEIGHT
  end

  #
  # The display most of the window is on; the first (the main one) if
  # it's on none.
  #
  def self.nearest( place, displays )
    best = displays.max_by { |d| overlap( place, d ).inject( :* ) }
    return overlap( place, best ).inject( :* ).positive? ? best : displays.first
  end

  #
  # How much of the place is on the display: width and height.
  #
  def self.overlap( place, display )
    return [ %i[x width], %i[y height] ].map do |at, size|
      last = [ place[ at ] + place[ size ], display[ at ] + display[ size ] ].min
      [ last - [ place[ at ], display[ at ] ].max, 0 ].max
    end
  end

  #
  # The place moved to be all on the display, and made smaller if it's
  # bigger than it.
  #
  def self.fit( place, display )
    fitted = {}
    [ %i[x width], %i[y height] ].each do |at, size|
      fitted[ size ] = [ place[ size ], display[ size ] ].min
      fitted[ at ] = place[ at ].clamp( display[ at ], display[ at ] + display[ size ] - fitted[ size ] )
    end
    return fitted
  end

  private_class_method :title_bar_on?, :nearest, :overlap, :fit


  private

  #
  # Read the file, if it's there.
  #
  def load_places
    return unless file && File.exist?( file )

    collect( @settings.read( file ) )
  end

  #
  # Collect the places in the file, by their paths. One that isn't
  # complete is skipped: that window opens centred.
  #
  def collect( obj, path = nil )
    obj.children.each do |child|
      child_path = path ? "#{path}.#{child.name}" : child.name
      place = KEYS.to_h { |key| [ key, child.find_child( key.to_s )&.value ] }
      @places[ child_path ] = place if usable?( place )
      collect( child, child_path )
    end
  end

  #
  # Are these all numbers, with a size?
  #
  def usable?( place )
    return place.values.all?( Integer ) && place[ :width ].positive? && place[ :height ].positive?
  end

  #
  # Write the file. If it can't be, a warning: the app carries on.
  #
  def save
    File.write( file, HEADER + lines( tree ).join )
  rescue SystemCallError => e
    @engine.warn format( NOT_SAVED_WARN, file, e.message )
  end

  #
  # The places as a tree of names, as gloo nests them. A window's own
  # numbers are under their keys (symbols), apart from names (strings).
  #
  def tree
    root = {}
    @places.each do |path, place|
      path.split( '.' ).inject( root ) { |node, name| node[ name ] ||= {} }.merge!( place )
    end
    return root
  end

  #
  # The tree as lines of gloo.
  #
  def lines( node, indent = '' )
    return node.flat_map do |name, value|
      next [ "#{indent}#{name} [int] : #{value}\n" ] unless value.is_a?( Hash )

      [ "#{indent}#{name} [can] :\n" ] + lines( value, "#{indent}  " )
    end
  end

end
