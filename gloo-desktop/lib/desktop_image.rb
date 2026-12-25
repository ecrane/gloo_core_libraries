# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# An image: [image]. A picture from a file, fitted to a box (Design
# Q8):
#   path    the file
#   width, height
#           the box, in pixels. Leave one out to keep the picture's
#           shape; both, for its own size.
#   fit     contain (the whole picture, with space around it), cover
#           (fills the box, cropped) or stretch (fills it, distorted)
#   on_click
#           run when it's clicked; `tell … to click` does the same
#
# A missing file shows nothing (the box stays) and warns. While the
# window is open, a change to path, width, height or fit shows at once.
#

class DesktopImage < Gloo::Core::Obj

  include DesktopScript
  include DesktopControl
  include DesktopErrors

  KEYWORD = 'image'.freeze
  KEYWORD_SHORT = 'img'.freeze
  PATH = 'path'.freeze
  WIDTH = 'width'.freeze
  HEIGHT = 'height'.freeze
  FIT = 'fit'.freeze
  ON_CLICK = 'on_click'.freeze
  CONTAIN = 'contain'.freeze
  FITS = [ CONTAIN, 'cover', 'stretch' ].freeze

  # The settings followed while the window is open.
  FOLLOWED = [ PATH, WIDTH, HEIGHT, FIT ].freeze
  BOUND = PATH

  NOT_OPEN_ERR = "Could not click %s: its window isn't open.".freeze
  NO_FILE_WARN = 'Could not show %s: %s'.freeze

  #
  # The name of the object type.
  #
  def self.typename
    return KEYWORD
  end

  #
  # The short name of the object type.
  #
  def self.short_typename
    return KEYWORD_SHORT
  end

  #
  # An image is more than a line tall.
  #
  def tall?
    return true
  end


  # ---------------------------------------------------------------------
  #    Children
  # ---------------------------------------------------------------------

  #
  # Does this object have children to add when it's created
  # (with create, not when a file is loaded)?
  #
  def add_children_on_create?
    return true
  end

  #
  # Add the default children.
  #
  def add_default_children
    fac = @engine.factory
    fac.create_string PATH, '', self
    fac.create_string FIT, CONTAIN, self
    fac.create_script ON_CLICK, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + CONTROL_MESSAGES + %w[click]
  end

  #
  # Click the image, as a person would: on_click runs. An error if its
  # window isn't open.
  #
  def msg_click
    return failed( format( NOT_OPEN_ERR, pn ) ) unless @view
    return failed( format( HIDDEN_ERR, pn ) ) unless shown?

    @view.click
  end


  # ---------------------------------------------------------------------
  #    The view
  # ---------------------------------------------------------------------

  #
  # The file to show, or nil for none: blank, or a file that isn't
  # there (which warns).
  #
  def file_path
    path = find_child_value( PATH ).to_s.strip
    return nil if path.empty?

    path = File.expand_path( path )
    return path if File.file?( path )

    @engine.warn format( NO_FILE_WARN, pn, Gloo::Core::NotFound.file( path ) )
    return nil
  end

  #
  # A side of the box: the child's value, or nil if it's missing or not
  # more than 0.
  #
  def side( name )
    value = find_child_value( name ).to_i
    return value.positive? ? value : nil
  end

  #
  # Does it run anything when clicked?
  #
  def clickable?
    return !find_child_value( ON_CLICK ).to_s.strip.empty?
  end

  #
  # The image's settings, as the backend wants them.
  #
  def view_settings
    return {
      path: file_path,
      width: side( WIDTH ),
      height: side( HEIGHT ),
      fit: choice_setting( FIT, FITS, CONTAIN ),
      clickable: clickable?,
      visible: visible?,
      stretch: stretch?
    }
  end

  #
  # Add the image to the window's view. A click runs on_click.
  #
  def make_view( window_view, parent )
    return window_view.add_image( parent, view_settings ) { run_desktop_script ON_CLICK }
  end


  # ---------------------------------------------------------------------
  #    Object Documentation
  # ---------------------------------------------------------------------

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'An image in a window, in a panel\'s elements: a picture from a file, fitted to a box.',
      :children => [
        '{path} (string) — the picture\'s file.',
        '{width} (integer) — the box\'s width in pixels.',
        '{height} (integer) — the box\'s height in pixels. Leave one side out to keep the picture\'s shape; both, for its own size.',
        '{fit} (string) — contain (the whole picture, with space around it), cover (fills the box, cropped) or stretch (fills the box, distorted). Missing means contain.',
        '{on_click} (script) — run when the image is clicked.',
        '{visible} (boolean) — shown or hidden; a hidden control takes no space. Missing means shown.',
        '{stretch} (boolean) — take the leftover space in its panel.'
      ],
      :messages => [
        'hide — Hide it (sets visible).',
        'show — Show it again.',
        'click — Click the image, as a person would: on_click runs. For tests and scripts.'
      ],
      :errors => [
        'Could not click {image}: it is hidden. (It, or a panel it is in, is hidden.)',
        "Could not click {image}: its window isn't open.",
        "A warning for a file that isn't there (Could not show {image}: File '{path}' was not found.); the box stays empty."
      ],
      :notes => 'While the window is open, a change to path, width, height or fit shows at once: put a new path to show another picture.',
      :examples => <<~EXAMPLES.strip
        picture [image] :
          path [string] : ~/pictures/cat.jpeg
          width [int] : 360
          height [int] : 360
          fit [string] : contain
          on_click [script] :
            show 'meow'
      EXAMPLES
    }
  end

end
