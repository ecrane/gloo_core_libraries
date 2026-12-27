# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# The wx backend's views. A window is a wx frame; its content panel is
# the frame's one child, so it fills it. Each [panel] is a wx panel
# with two sizers: an inner one that lays out its elements (vertical
# or horizontal) and an outer one across it that gives the padding,
# places the group (valign for a vertical panel, align for a
# horizontal one) and, with a frame, draws the box. A form's inner
# sizer is a grid of two columns, labels and controls. A disabled or
# hidden wx panel disables or hides everything in it.
#
# Every call back into gloo (closing, shown, a click) goes through the
# backend's run_gloo, so Ctrl-C stops that script and an error can't
# reach wx's own code.
#

module DesktopBackend

  #
  # Turning gloo's names into wx's.
  #
  module WxNames

    # How much a framed panel's box takes up, on each side, for wrapping.
    FRAME_INDENT = 12

    WEIGHTS = {
      'light' => :FONTWEIGHT_LIGHT,
      'normal' => :FONTWEIGHT_NORMAL,
      'medium' => :FONTWEIGHT_MEDIUM,
      'semibold' => :FONTWEIGHT_SEMIBOLD,
      'bold' => :FONTWEIGHT_BOLD,
      'heavy' => :FONTWEIGHT_HEAVY
    }.freeze

    #
    # The sizer flag placing something left, center or right.
    #
    def self.halign( name )
      return ::Wx::ALIGN_CENTER_HORIZONTAL if name == 'center'
      return ::Wx::ALIGN_RIGHT if name == 'right'

      return ::Wx::ALIGN_LEFT
    end

    #
    # The sizer flag placing something top, center or bottom.
    #
    def self.valign( name )
      return ::Wx::ALIGN_CENTER_VERTICAL if name == 'center'
      return ::Wx::ALIGN_BOTTOM if name == 'bottom'

      return ::Wx::ALIGN_TOP
    end

    #
    # A font weight.
    #
    def self.weight( name )
      return ::Wx::FontWeight.const_get( WEIGHTS[ name ] )
    end

    #
    # A wx colour for a name or #rrggbb, or nil (and a warning) if wx
    # doesn't know it.
    #
    def self.colour( engine, name )
      return ::Wx::Colour.new( name )
    rescue ArgumentError
      engine.warn "'#{name}' is not a color wx knows; using the normal color."
      return nil
    end

    #
    # Is there a font by that name? wx takes any name, and quietly uses
    # another font. A warning if there isn't.
    #
    def self.font_name( engine, name )
      return name if ::Wx::Font.new( ::Wx::FontInfo.new( 12 ) ).set_face_name( name )

      engine.warn "'#{name}' is not a font on this computer; using the normal one."
      return nil
    end

    #
    # The font for a text style, from the control's own font. Built new
    # from its face name: on macOS a copy of the system font won't go
    # italic, but a font made with the same face name will.
    #
    def self.font( engine, style, base_font )
      face = font_name( engine, style[ :font ] ) if style[ :font ]
      info = ::Wx::FontInfo.new( style[ :size ] || base_font.get_point_size )
      info = info.face_name( face || base_font.get_face_name )
      info = info.weight( style[ :weight ] ? weight( style[ :weight ] ) : base_font.get_weight )
      info = info.italic if style[ :italic ]
      info = info.underlined if style[ :underline ]
      return ::Wx::Font.new( info )
    end

    #
    # Give a control its text style (or plain text, for none), starting
    # from the font and colour it had.
    #
    def self.apply_style( engine, control, style, base_font, base_colour )
      control.set_font( font( engine, style, base_font ) )
      colour = style[ :color ] ? colour( engine, style[ :color ] ) : nil
      control.set_foreground_colour( colour || base_colour )
    end

  end

  #
  # A panel in a wx window.
  #
  class WxPanelView

    attr_reader :wx, :container, :indent

    # The space between a form's labels and its controls.
    LABEL_GAP = 8
    # How far down a label starts beside a tall control, to line up with
    # its first line.
    TALL_LABEL_DROP = 3

    #
    # Make the panel inside the parent wx window, with its settings.
    # indent is how much narrower than the window its inside is, for
    # wrapping text.
    #
    def initialize( window_view, parent_wx, settings, indent )
      @window_view = window_view
      @settings = settings
      @vertical = settings[ :layout ] != 'horizontal'
      @form = settings[ :layout ] == 'form'
      @wx = ::Wx::Panel.new( parent_wx )
      @inner = make_inner( settings )
      make_outer( settings )
      @inner_item = @outer.add( @inner, 1, group_flag | ::Wx::ALL, settings[ :padding ] )
      @wx.set_sizer( @outer )
      @count = 0
      @indent = indent + ( 2 * settings[ :padding ] ) + ( settings[ :frame ] ? 2 * WxNames::FRAME_INDENT : 0 )
      update( settings, relayout: false )
    end

    #
    # Add an element's wx window: after the spacing, placed by the
    # panel's alignment, or taking the leftover space if it stretches.
    # expand: fill the panel across (for text aligned within itself).
    # one_line: only as tall as it is, even when it stretches along a
    # horizontal panel (a one-line field).
    # align: where it sits across a vertical panel (left, center,
    # right), in place of the panel's own align.
    #
    def add_item( window, settings, expand: false, align: nil, one_line: false )
      return add_to_form( window, settings, expand ) if @form

      @inner.add_spacer( @settings[ :spacing ] ) if @count.positive?
      @count += 1
      if settings[ :stretch ]
        # The elements now fill the panel both ways.
        @inner_item.set_flag( ::Wx::EXPAND | ::Wx::ALL )
        @inner.add( window, 1, one_line && !@vertical ? item_flag : ::Wx::EXPAND )
      elsif expand
        @inner.add( window, 0, ::Wx::EXPAND )
      elsif align && @vertical
        @inner.add( window, 0, WxNames.halign( align ) )
      else
        @inner.add( window, 0, item_flag )
      end
    end

    #
    # Add the next control's label to a form (blank for none), in the left
    # column, right-aligned.
    #
    def add_row_label( settings )
      return WxRowLabelView.new( self, @inner, settings )
    end

    #
    # Are the panel's elements laid out top to bottom?
    #
    def vertical?
      return @vertical
    end

    #
    # Do one-line fields and pickers fill the panel across? In a
    # vertical panel, and in a form's right column.
    #
    def fields_fill?
      return @vertical || @form
    end

    #
    # Does a panel inside this one fill it across, so the inner panel's
    # own alignment has room to show? Yes if it's aligned away from the
    # start: across a vertical panel, its align isn't left; across a
    # horizontal one, its valign isn't top. A form does too, so its
    # fields widen with the window. (A label aligned by its
    # style fills across the same way.)
    #
    def fill_across?( settings )
      return settings[ :align ] != 'left' || settings[ :layout ] == 'form' if @vertical

      return settings[ :valign ] != 'top'
    end

    #
    # The least room the panel's elements need, with the space around
    # them.
    #
    def least_size
      return @outer.get_min_size
    end

    #
    # Place the group of elements up and down a vertical panel, by its
    # valign. When they're too tall for the panel they start at its top,
    # so it's the end that's cut off, not the start.
    #
    def place_group
      return if !@vertical || @settings[ :valign ] == 'top' || @inner_item.get_flag.anybits?( ::Wx::EXPAND )

      fits = least_size.height <= @wx.get_size.height
      @inner_item.set_flag( ( fits ? group_flag : ::Wx::ALIGN_TOP ) | ::Wx::ALL )
    end

    #
    # The panel's settings changed while the window is open: shown or
    # hidden, enabled or disabled.
    #
    def update( settings, relayout: true )
      @settings = settings
      @wx.show( settings[ :visible ] )
      @wx.enable( settings[ :enabled ] )
      @window_view.relayout if relayout
    end


    private

    #
    # The inner sizer, that lays out the elements. In a form, the
    # controls' column takes the width left by the labels.
    #
    def make_inner( settings )
      return ::Wx::BoxSizer.new( @vertical ? ::Wx::VERTICAL : ::Wx::HORIZONTAL ) unless @form

      grid = ::Wx::FlexGridSizer.new( 2, settings[ :spacing ], LABEL_GAP )
      grid.add_growable_col( 1 )
      return grid
    end

    #
    # Add an element to a form's right column. One that stretches has its
    # row take the leftover height.
    #
    def add_to_form( window, settings, expand )
      if settings[ :stretch ]
        @inner_item.set_flag( ::Wx::EXPAND | ::Wx::ALL )
        @inner.add_growable_row( @count )
      end
      flag = expand || settings[ :stretch ] ? ::Wx::EXPAND : ::Wx::ALIGN_CENTER_VERTICAL
      @inner.add( window, 0, flag )
      @count += 1
    end

    #
    # The outer sizer, across the inner one: a box with a frame.
    #
    def make_outer( settings )
      across = @vertical ? ::Wx::HORIZONTAL : ::Wx::VERTICAL
      if settings[ :frame ]
        @outer = ::Wx::StaticBoxSizer.new( across, @wx, settings[ :title ].to_s )
        @container = @outer.get_static_box
      else
        @outer = ::Wx::BoxSizer.new( across )
        @container = @wx
      end
    end

    #
    # Where the group of elements sits: valign for a vertical panel,
    # align for a horizontal one.
    #
    def group_flag
      return WxNames.valign( @settings[ :valign ] ) if @vertical

      return WxNames.halign( @settings[ :align ] )
    end

    #
    # Where each element sits across the panel: align for a vertical
    # panel, valign for a horizontal one.
    #
    def item_flag
      return WxNames.halign( @settings[ :align ] ) if @vertical

      return WxNames.valign( @settings[ :valign ] )
    end

  end

  #
  # A control's label in a form's left column.
  #
  class WxRowLabelView

    #
    # Make the label in the form's grid.
    #
    def initialize( panel, grid, settings )
      @wx = ::Wx::StaticText.new( panel.container, label: settings[ :text ] )
      if settings[ :tall ]
        grid.add( @wx, 0, ::Wx::ALIGN_RIGHT | ::Wx::ALIGN_TOP | ::Wx::TOP, WxPanelView::TALL_LABEL_DROP )
      else
        grid.add( @wx, 0, ::Wx::ALIGN_RIGHT | ::Wx::ALIGN_CENTER_VERTICAL )
      end
      update( settings )
    end

    #
    # The label changed while the window is open, or is shown or hidden
    # with its control. The control's own update lays the window out.
    #
    def update( settings )
      @wx.set_label( settings[ :text ] )
      @wx.show( settings[ :visible ] )
    end

  end

  #
  # A label in a wx window.
  #
  class WxLabelView

    # The narrowest that wrapped text can be made.
    SMALLEST_WRAP = 80

    #
    # Make the label in the panel. Text aligned by its style fills the
    # panel across, so the alignment shows.
    #
    def initialize( window_view, panel, settings )
      @window_view = window_view
      @panel = panel
      align = settings[ :style ][ :align ]
      style = align ? ( text_align( align ) | ::Wx::ST_NO_AUTORESIZE ) : 0
      @wx = ::Wx::StaticText.new( panel.container, label: settings[ :text ], style: style )
      @base_font = @wx.get_font
      @base_colour = @wx.get_foreground_colour
      panel.add_item( @wx, settings, expand: !align.nil? )
      update( settings, relayout: false )
    end

    #
    # The label's settings changed while the window is open.
    #
    def update( settings, relayout: true )
      @settings = settings
      @wx.show( settings.fetch( :visible, true ) )
      WxNames.apply_style( @window_view.engine, @wx, settings[ :style ], @base_font, @base_colour )
      rewrap
      @window_view.relayout if relayout
    end

    #
    # Count wrapped text as small as it can be, one short line, while the
    # window's smallest size is worked out.
    #
    def hold_small
      @wx.set_min_size( ::Wx::Size.new( SMALLEST_WRAP, @wx.get_char_height ) ) if @settings[ :wrap ]
    end

    #
    # Back to the size of its text.
    #
    def let_go
      @wx.set_min_size( ::Wx::Size.new( -1, -1 ) ) if @settings[ :wrap ]
    end

    #
    # Put the text back, wrapped to the window's width if it wraps.
    #
    def rewrap
      # wx skips a wrap to the width it last had, even for new text.
      @wx.wrap( -1 ) if @settings[ :wrap ]
      @wx.set_label( @settings[ :text ] )
      @wx.wrap( @window_view.wrap_width( @panel ) ) if @settings[ :wrap ]
    end


    private

    #
    # The window style aligning text within the label.
    #
    def text_align( name )
      return ::Wx::ALIGN_CENTRE_HORIZONTAL if name == 'center'
      return ::Wx::ALIGN_RIGHT if name == 'right'

      return ::Wx::ALIGN_LEFT
    end

  end

  #
  # A button in a wx window.
  #
  class WxButtonView

    #
    # Make the button in the panel; a click runs the block (in gloo).
    #
    def initialize( window_view, panel, settings, &on_click )
      @window_view = window_view
      @wx = ::Wx::Button.new( panel.container, label: settings[ :label ] )
      @base_font = @wx.get_font
      @base_colour = @wx.get_foreground_colour
      panel.add_item( @wx, settings )
      backend = window_view.backend
      # Enter clicks the default button even while it's hidden: not then.
      @wx.evt_button( @wx.id ) { backend.run_gloo( &on_click ) if @wx.is_shown_on_screen }
      @wx.set_default if settings[ :default ]
      update( settings, relayout: false )
    end

    #
    # Click the button, as a person would: the same wx event a click
    # sends, so it runs on_click the same way.
    #
    def click
      event = ::Wx::CommandEvent.new( ::Wx::EVT_BUTTON, @wx.id )
      @wx.event_handler.process_event( event )
    end

    #
    # The button's settings changed while the window is open.
    #
    def update( settings, relayout: true )
      @wx.set_label( settings[ :label ] )
      @wx.show( settings.fetch( :visible, true ) )
      @wx.enable( settings[ :enabled ] )
      WxNames.apply_style( @window_view.engine, @wx, settings[ :style ], @base_font, @base_colour )
      @window_view.relayout if relayout
    end

  end

  #
  # A link in a wx window: wx's hyperlink control, for a [link] and for
  # a [button] with look : link. A click runs the block (in gloo)
  # instead of wx opening the url itself: a link's block opens it
  # through the backend, a button's runs on_click. The style's align
  # places it in a vertical panel; a link is always underlined.
  #
  class WxLinkView

    #
    # Make the link in the panel; a click runs the block (in gloo).
    #
    def initialize( window_view, panel, settings, &on_click )
      @window_view = window_view
      @on_click = on_click
      # A url wx can't follow: the block does it.
      @wx = ::Wx::HyperlinkCtrl.new( panel.container, ::Wx::ID_ANY, text( settings ), ' ' )
      @base_font = @wx.get_font
      @base_colour = @wx.get_normal_colour
      @base_hover = @wx.get_hover_colour
      panel.add_item( @wx, settings, align: settings[ :style ][ :align ] )
      backend = window_view.backend
      @wx.evt_hyperlink( @wx.id ) { backend.run_gloo( &on_click ) }
      update( settings, relayout: false )
    end

    #
    # Click the link, as a person would.
    #
    def click
      @window_view.backend.run_gloo( &@on_click )
    end

    #
    # The link's settings changed while the window is open.
    #
    def update( settings, relayout: true )
      @wx.set_label( text( settings ) )
      @wx.show( settings.fetch( :visible, true ) )
      @wx.enable( settings.fetch( :enabled, true ) )
      style = { underline: true }.merge( settings[ :style ] )
      @wx.set_font( WxNames.font( @window_view.engine, style, @base_font ) )
      colour = style[ :color ] ? WxNames.colour( @window_view.engine, style[ :color ] ) : nil
      @wx.set_normal_colour( colour || @base_colour )
      @wx.set_hover_colour( colour || @base_hover )
      # Not shown as visited: it's the same link each time.
      @wx.set_visited_colour( colour || @base_colour )
      @wx.invalidate_best_size
      @window_view.relayout if relayout
    end


    private

    #
    # The text shown: a button's label or a link's text.
    #
    def text( settings )
      return settings[ :label ] || settings[ :text ]
    end

  end

  #
  # An image in a wx window: a picture fitted to its box.
  #
  class WxImageView

    #
    # Make the image in the panel; a click runs the block (in gloo).
    #
    def initialize( window_view, panel, settings, &on_click )
      @window_view = window_view
      @on_click = on_click
      @wx = ::Wx::StaticBitmap.new( panel.container, ::Wx::ID_ANY, bitmap( settings ) )
      panel.add_item( @wx, settings )
      watch_clicks
      update( settings, relayout: false )
    end

    #
    # Click the image, as a person would.
    #
    def click
      @window_view.backend.run_gloo( &@on_click )
    end

    #
    # The image's settings changed while the window is open: show the
    # picture again, fitted.
    #
    def update( settings, relayout: true )
      @clickable = settings[ :clickable ]
      @wx.show( settings.fetch( :visible, true ) )
      @wx.set_cursor( @clickable ? ::Wx::Cursor.new( ::Wx::StockCursor::CURSOR_HAND ) : ::Wx::NULL_CURSOR )
      return unless relayout

      @wx.set_bitmap( bitmap( settings ) )
      @window_view.relayout
    end


    private

    #
    # A click is the button going down on the picture, then up. On macOS
    # the native image view sends the mouse-up twice for one click, so a
    # mouse-up only counts after a mouse-down here.
    #
    def watch_clicks
      backend = @window_view.backend
      @wx.evt_left_down do |event|
        @pressed = true
        event.skip
      end
      @wx.evt_leave_window do |event|
        @pressed = false
        event.skip
      end
      @wx.evt_left_up do |_event|
        pressed = @pressed
        @pressed = false
        backend.run_gloo( &@on_click ) if pressed && @clickable
      end
    end

    #
    # The picture as a bitmap the size of its box; an empty box if
    # there's no picture. On a Retina screen it's made with twice the
    # pixels, so it stays sharp.
    #
    def bitmap( settings )
      image = load( settings[ :path ] )
      if image
        width, height = box( image.width, image.height, settings[ :width ], settings[ :height ] )
      else
        width = settings[ :width ] || settings[ :height ] || 1
        height = settings[ :height ] || settings[ :width ] || 1
      end
      return screen_bitmap( image, width, height, settings[ :fit ] )
    end

    #
    # The bitmap for a box of width by height (in screen points): the
    # picture fitted to it, or clear.
    #
    def screen_bitmap( image, width, height, fit )
      scale = @window_view.scale
      pixel_width = [ ( width * scale ).round, 1 ].max
      pixel_height = [ ( height * scale ).round, 1 ].max
      pixels = image ? fitted( image, pixel_width, pixel_height, fit ) : blank( pixel_width, pixel_height )
      bitmap = ::Wx::Bitmap.new( pixels )
      bitmap.set_scale_factor( scale )
      return bitmap
    end

    #
    # Read the picture, or nil (and a warning) if wx can't. Nil for no
    # path.
    #
    def load( path )
      return nil unless path

      image = ::Wx::Image.new
      # no_log keeps wx from showing its own error box; it returns nil,
      # so the result is kept inside it.
      ok = false
      ::Wx::LogNull.no_log { ok = image.load_file( path ) }
      return image if ok && image.ok?

      @window_view.engine.warn "Could not show the picture '#{path}': wx can't read it."
      return nil
    end

    #
    # The box: as given, or with a side left out, worked out from the
    # picture's shape; with both left out, the picture's own size.
    #
    def box( image_width, image_height, width, height )
      return [ image_width, image_height ] if width.nil? && height.nil?
      return [ width, ( image_height * width.to_f / image_width ).round ] if height.nil?
      return [ ( image_width * height.to_f / image_height ).round, height ] if width.nil?

      return [ width, height ]
    end

    #
    # The picture fitted to the box: contain, cover or stretch.
    #
    def fitted( image, width, height, fit )
      quality = ::Wx::ImageResizeQuality::IMAGE_QUALITY_HIGH
      return image.scale( width, height, quality ) if fit == 'stretch'

      scales = [ width.to_f / image.width, height.to_f / image.height ]
      scale = fit == 'cover' ? scales.max : scales.min
      new_width = [ ( image.width * scale ).round, 1 ].max
      new_height = [ ( image.height * scale ).round, 1 ].max
      scaled = image.scale( new_width, new_height, quality )
      return cropped( scaled, width, height ) if fit == 'cover'

      return padded( scaled, width, height )
    end

    #
    # The middle of the picture, the size of the box.
    #
    def cropped( image, width, height )
      x = ( image.width - width ) / 2
      y = ( image.height - height ) / 2
      return image.get_sub_image( ::Wx::Rect.new( x, y, width, height ) )
    end

    #
    # The picture in the middle of the box, with clear space around it.
    #
    def padded( image, width, height )
      image.init_alpha unless image.has_alpha
      x = ( width - image.width ) / 2
      y = ( height - image.height ) / 2
      return image.resize( ::Wx::Size.new( width, height ), ::Wx::Point.new( x, y ) )
    end

    #
    # A clear picture the size of the box.
    #
    def blank( width, height )
      image = ::Wx::Image.new( 1, 1 )
      image.init_alpha
      image.set_alpha( 0, 0, 0 )
      return image.resize( ::Wx::Size.new( width, height ), ::Wx::Point.new( 0, 0 ) )
    end

  end

  #
  # What the input controls in a wx window share: focus, and passing on
  # what a person does to the owner. Each one sets @wx, its wx control.
  #
  class WxInputView

    #
    # Set up the view for its owner ([field], [checkbox]…).
    #
    def initialize( window_view, owner )
      @window_view = window_view
      @owner = owner
    end

    #
    # Give the control the focus. (On a Mac, a checkbox only takes it
    # with Keyboard navigation on, in System Settings.)
    #
    def focus
      @wx.set_focus
    end


    private

    #
    # Show or hide it, enable or disable it, and lay the window out
    # again.
    #
    def show_state( settings, relayout )
      @wx.show( settings.fetch( :visible, true ) )
      @wx.enable( settings[ :enabled ] )
      @window_view.relayout if relayout
    end

    #
    # Follow the focus. The events are skipped (passed on), or the
    # native control wouldn't act on them.
    #
    def watch_focus( control = @wx )
      control.evt_set_focus do |event|
        to_gloo { @owner.view_focused }
        event.skip
      end
      control.evt_kill_focus do |event|
        to_gloo { @owner.view_blurred }
        event.skip
      end
    end

    #
    # Run a person's action in gloo; nothing once the window is closing
    # (wx takes the focus away as it goes).
    #
    def to_gloo( &block )
      @window_view.backend.run_gloo( &block ) if @window_view.open?
    end

  end

  #
  # A field in a wx window: a text box, of one line or several. The
  # [field] keeps the value; the view shows what it's given and passes on
  # what a person does.
  #
  class WxFieldView < WxInputView

    # The least width of a field, and height of a multiline one. A field
    # in a vertical panel fills it across.
    MIN_WIDTH = 160
    MIN_MULTILINE_HEIGHT = 80

    #
    # Make the field in the panel, for its owner ([field]). Only a field
    # with on_submit asks for Enter (TE_PROCESS_ENTER); otherwise it goes
    # to the window's default button.
    #
    def initialize( window_view, panel, settings, owner )
      super( window_view, owner )
      multiline = settings[ :multiline ]
      style = 0
      style |= ::Wx::TE_MULTILINE if multiline
      style |= ::Wx::TE_PROCESS_ENTER if settings[ :submits ]
      @wx = ::Wx::TextCtrl.new( panel.container, style: style )
      @wx.set_min_size( ::Wx::Size.new( MIN_WIDTH, multiline ? MIN_MULTILINE_HEIGHT : -1 ) )
      panel.add_item( @wx, settings, expand: panel.fields_fill?, one_line: !multiline )
      update( settings, relayout: false )
      watch( settings[ :submits ] )
    end

    #
    # Type, as a person would: replaces the text, with the same wx event
    # typing sends (set_value fires it).
    #
    def type( text )
      @wx.set_value( text )
    end

    #
    # Press Enter in a field that uses it, as a person would: the same wx
    # event.
    #
    def press_enter
      event = ::Wx::CommandEvent.new( ::Wx::EVT_TEXT_ENTER, @wx.id )
      @wx.event_handler.process_event( event )
    end

    #
    # The field's settings changed while the window is open. The text is
    # written only when it differs, and with change_value (no text
    # event), so it isn't taken for typing.
    #
    def update( settings, relayout: true )
      @wx.change_value( settings[ :text ] ) unless @wx.get_value == settings[ :text ]
      show_state( settings, relayout )
    end


    private

    #
    # Follow what a person does. wx only lets a field made to process
    # Enter (submits) listen for it.
    #
    def watch( submits )
      @wx.evt_text( @wx.id ) { to_gloo { @owner.view_entered( @wx.get_value ) } }
      @wx.evt_text_enter( @wx.id ) { to_gloo { @owner.view_submitted } } if submits
      watch_focus
    end

  end

  #
  # A checkbox in a wx window, with its text beside it.
  #
  class WxCheckboxView < WxInputView

    #
    # Make the checkbox in the panel, for its owner ([checkbox]).
    #
    def initialize( window_view, panel, settings, owner )
      super( window_view, owner )
      @wx = ::Wx::CheckBox.new( panel.container, label: settings[ :text ] )
      panel.add_item( @wx, settings )
      update( settings, relayout: false )
      @wx.evt_checkbox( @wx.id ) { to_gloo { @owner.view_entered( @wx.is_checked ) } }
      watch_focus
    end

    #
    # Click the checkbox, as a person would: it changes, and sends the
    # same wx event.
    #
    def click
      @wx.set_value( !@wx.is_checked )
      event = ::Wx::CommandEvent.new( ::Wx::EVT_CHECKBOX, @wx.id )
      @wx.event_handler.process_event( event )
    end

    #
    # The checkbox's settings changed while the window is open. (Setting
    # it from code sends no wx event.)
    #
    def update( settings, relayout: true )
      @wx.set_label( settings[ :text ] )
      @wx.set_value( settings[ :checked ] )
      show_state( settings, relayout )
    end

  end

  #
  # A drop-down in a wx window. The [choice] keeps the options and the
  # value; the view works by position in the list.
  #
  class WxChoiceView < WxInputView

    #
    # Make the drop-down in the panel, for its owner ([choice]).
    #
    def initialize( window_view, panel, settings, owner )
      super( window_view, owner )
      @options = settings[ :options ]
      @wx = ::Wx::Choice.new( panel.container, choices: @options )
      panel.add_item( @wx, settings, one_line: true )
      update( settings, relayout: false )
      @wx.evt_choice( @wx.id ) { to_gloo { @owner.view_picked( @wx.get_selection ) } }
      watch_focus
    end

    #
    # Pick the option at a position, as a person would: it's selected, and
    # sends the same wx event.
    #
    def pick( index )
      @wx.set_selection( index )
      event = ::Wx::CommandEvent.new( ::Wx::EVT_CHOICE, @wx.id )
      @wx.event_handler.process_event( event )
    end

    #
    # The drop-down's settings changed while the window is open. (Setting
    # it from code sends no wx event.) New options are put in first, as
    # that loses which one is selected.
    #
    def update( settings, relayout: true )
      unless settings[ :options ] == @options
        @options = settings[ :options ]
        @wx.set( @options )
        @wx.invalidate_best_size
      end
      @wx.set_selection( settings[ :picked ] || ::Wx::NOT_FOUND )
      show_state( settings, relayout )
    end

  end

  #
  # A date picker in a wx window: a checkbox (if it can be blank), then
  # the native picker, hidden while there's no date. The native picker
  # can't be empty.
  #
  class WxDatePickerView < WxInputView

    #
    # Make the date picker in the panel, for its owner ([date_picker]).
    #
    def initialize( window_view, panel, settings, owner )
      super( window_view, owner )
      @wx = ::Wx::Panel.new( panel.container )
      row = ::Wx::BoxSizer.new( ::Wx::HORIZONTAL )
      make_checkbox( row ) if settings[ :allow_blank ]
      make_picker( row )
      @wx.set_sizer( row )
      panel.add_item( @wx, settings, one_line: true )
      update( settings, relayout: false )
    end

    #
    # Pick a date (nil for none), as a person would.
    #
    def pick( date )
      show_date( date )
      to_gloo { @owner.view_entered( date ) }
    end

    #
    # Give it the focus: the picker, or with no date, the checkbox.
    #
    def focus
      ( @picker.is_shown ? @picker : @checkbox ).set_focus
    end

    #
    # The date picker's settings changed while the window is open.
    # (Setting it from code sends no wx event.)
    #
    def update( settings, relayout: true )
      show_date( settings[ :date ] )
      show_state( settings, relayout )
    end


    private

    #
    # The checkbox for having a date. Ticked, it's today.
    #
    def make_checkbox( row )
      @checkbox = ::Wx::CheckBox.new( @wx, label: '' )
      row.add( @checkbox, 0, ::Wx::ALIGN_CENTER_VERTICAL | ::Wx::RIGHT, 4 )
      @checkbox.evt_checkbox( @checkbox.id ) { pick( @checkbox.is_checked ? ::Date.today : nil ) }
      watch_focus( @checkbox )
    end

    #
    # The native picker, with a calendar that drops down. It keeps its
    # space while it's hidden, so nothing moves.
    #
    def make_picker( row )
      style = ::Wx::DP_DROPDOWN | ::Wx::DP_SHOWCENTURY
      @picker = ::Wx::DatePickerCtrl.new( @wx, dt: ::Date.today, style: style )
      row.add( @picker, 0, ::Wx::ALIGN_CENTER_VERTICAL | ::Wx::RESERVE_SPACE_EVEN_IF_HIDDEN )
      @picker.evt_date_changed( @picker.id ) { to_gloo { @owner.view_entered( @picker.get_value.to_date ) } }
      watch_focus( @picker )
    end

    #
    # Show a date, or none: the checkbox unticked and the picker hidden.
    # Without a checkbox, none shows as today.
    #
    def show_date( date )
      @checkbox&.set_value( !date.nil? )
      @picker.set_value( date || ::Date.today )
      @picker.show( !date.nil? || @checkbox.nil? )
    end

  end

  #
  # The list in a table: a virtual ListCtrl in report mode. wx asks for
  # each cell as it draws, so any number of rows costs the same, and a
  # sort or search is just new rows. Made when first needed, as wx is
  # only loaded then.
  #
  module WxTableList

    #
    # The list class: a ::Wx::ListCtrl whose rows are set from outside.
    #
    def self.klass
      @klass ||= Class.new( ::Wx::ListCtrl ) do
        attr_accessor :rows

        # Make the list in the parent wx window, with any extra style.
        def initialize( parent, style = 0 )
          super( parent, style: ::Wx::LC_REPORT | ::Wx::LC_VIRTUAL | ::Wx::LC_SINGLE_SEL | style )
          @rows = []
          enable_alternate_row_colours( true )
        end

        # wx asks for a cell as it draws: the row at that position, the
        # column's text.
        def on_get_item_text( item, column )
          return @rows.dig( item, column ).to_s
        end
      end
    end

  end

  #
  # A table in a wx window: a search box (with a filter), above the
  # list. The [table_view] does the searching, sorting and selecting;
  # the view shows what it's given and passes on what a person does,
  # by position on screen.
  #
  class WxTableView

    # The smallest a table can be made: a few rows.
    SMALLEST_WIDTH = 200
    SMALLEST_HEIGHT = 120

    # A column with no width given starts this wide; the last column is
    # never narrower.
    DEFAULT_WIDTH = 150

    #
    # Make the table in the panel, for its owner ([table_view]).
    #
    def initialize( window_view, panel, settings, owner )
      @window_view = window_view
      @backend = window_view.backend
      @owner = owner
      @wx = ::Wx::Panel.new( panel.container )
      sizer = ::Wx::BoxSizer.new( ::Wx::VERTICAL )
      make_search( sizer ) if settings[ :filter ]
      @list = WxTableList.klass.new( @wx )
      sizer.add( @list, 1, ::Wx::EXPAND )
      @wx.set_sizer( sizer )
      watch_list
      panel.add_item( @wx, settings, expand: true )
      update( settings, relayout: false )
    end

    #
    # Count the table as small as it can be, while the window's smallest
    # size is worked out: wx would ask for room for every column.
    #
    def hold_small
      @own_min = @wx.get_min_size
      @wx.set_min_size( ::Wx::Size.new( SMALLEST_WIDTH, SMALLEST_HEIGHT ) )
    end

    #
    # Back to the size it asks for.
    #
    def let_go
      @wx.set_min_size( @own_min )
    end

    #
    # The table's settings changed: the columns, the rows, the sort
    # arrow, the selection, the search box.
    #
    def update( settings, relayout: true )
      set_columns( settings ) if columns_changed?( settings )
      @settings = settings
      @list.rows = settings[ :rows ]
      @list.set_item_count( settings[ :rows ].size )
      @list.refresh
      show_sort( settings[ :sort ] )
      show_selected( settings[ :selected ] )
      show_filter( settings[ :filter ] )
      @wx.show( settings.fetch( :visible, true ) )
      @window_view.relayout if relayout
    end


    private

    #
    # The search box, above the list. TE_PROCESS_ENTER, so Enter comes
    # here rather than to the window.
    #
    def make_search( sizer )
      @search = ::Wx::TextCtrl.new( @wx, style: ::Wx::TE_PROCESS_ENTER )
      sizer.add( @search, 0, ::Wx::EXPAND | ::Wx::BOTTOM, 6 )
      @search.evt_text( @search.id ) { to_gloo { @owner.view_filtered( @search.get_value ) } }
      @search.evt_text_enter( @search.id ) { into_rows }
      # Down moves into the rows too; any other key as normal.
      @search.evt_key_down do |event|
        event.get_key_code == ::Wx::K_DOWN ? into_rows : event.skip
      end
    end

    #
    # Follow what a person does in the list: select, open (double-click
    # or Enter), click a heading; and keep the last column filling it.
    #
    def watch_list
      @list.evt_list_item_selected( @list.id ) do |event|
        # Selecting from code fires this too: not passed on.
        to_gloo { @owner.view_selected( event.get_index ) } unless @selecting
      end
      @list.evt_list_item_activated( @list.id ) { |event| to_gloo { @owner.view_opened( event.get_index ) } }
      @list.evt_list_col_click( @list.id ) { |event| to_gloo { @owner.view_sorted( event.get_column ) } }
      @list.evt_size do |event|
        stretch_last_column
        event.skip
      end
      # The last column fills the rest, so it isn't dragged itself (that
      # left a gap until the next resize).
      @list.evt_list_col_begin_drag( @list.id ) do |event|
        event.veto if event.get_column == @list.get_column_count - 1
      end
      # After another column is dragged, the last takes up the change;
      # later, as the new width is set only once the event is done.
      @list.evt_list_col_end_drag( @list.id ) { ::Wx::Timer.after( 1 ) { stretch_last_column if @list } }
    end

    #
    # Run a person's action in gloo.
    #
    def to_gloo( &block )
      @backend.run_gloo( &block )
    end

    #
    # From the search box into the rows (Enter or Down): the list takes
    # the focus, and the table selects the first row if none is.
    #
    def into_rows
      @list.set_focus
      to_gloo { @owner.view_filter_entered }
    end

    #
    # Are the columns (headings or widths) different from those shown?
    #
    def columns_changed?( settings )
      return true unless @settings

      return @settings[ :columns ] != settings[ :columns ] || @settings[ :widths ] != settings[ :widths ]
    end

    #
    # Make the columns again: headings, and widths (or the default).
    #
    def set_columns( settings )
      @list.delete_all_columns
      settings[ :columns ].each_with_index do |heading, i|
        width = settings[ :widths ][ i ] || DEFAULT_WIDTH
        @list.insert_column( i, heading, ::Wx::LIST_FORMAT_LEFT, width )
      end
      stretch_last_column
    end

    #
    # Stretch the last column to fill the list's width.
    #
    def stretch_last_column
      last = @list.get_column_count - 1
      return if last.negative?

      fixed = ( 0...last ).sum { |i| @list.get_column_width( i ) }
      room = @list.get_client_size.width - fixed
      @list.set_column_width( last, [ room, DEFAULT_WIDTH ].max )
    end

    #
    # The sort arrow on the sort column, or none.
    #
    def show_sort( sort )
      if sort
        @list.show_sort_indicator( sort[ :column ], sort[ :ascending ] )
      else
        @list.remove_sort_indicator
      end
    end

    #
    # Select the row at a position (nil for none), and scroll to it.
    # wx fires its selected event for this too; @selecting keeps it from
    # being passed on.
    #
    def show_selected( index )
      @selecting = true
      deselect_all
      return unless index

      state = ::Wx::LIST_STATE_SELECTED | ::Wx::LIST_STATE_FOCUSED
      @list.set_item_state( index, state, state )
      @list.ensure_visible( index )
    ensure
      @selecting = false
    end

    #
    # Clear the selection on screen.
    #
    def deselect_all
      index = @list.get_next_item( -1, ::Wx::LIST_NEXT_ALL, ::Wx::LIST_STATE_SELECTED )
      while index >= 0
        @list.set_item_state( index, 0, ::Wx::LIST_STATE_SELECTED )
        index = @list.get_next_item( index, ::Wx::LIST_NEXT_ALL, ::Wx::LIST_STATE_SELECTED )
      end
    end

    #
    # The search box's text and placeholder. The text is written only
    # when it differs, and with change_value (no text event), so typing
    # doesn't echo back.
    #
    def show_filter( filter )
      return unless @search && filter

      @search.set_hint( filter[ :placeholder ].to_s )
      @search.change_value( filter[ :criteria ].to_s ) unless @search.get_value == filter[ :criteria ].to_s
    end

  end

  #
  # A wx window.
  #
  class WxWindowView

    attr_reader :owner, :backend, :frame

    #
    # Make the window (not shown yet) for its owner (the [window]
    # object), with its settings.
    #
    def initialize( backend, owner, title:, width:, height:, resizable:, own_size:, position: nil )
      @backend = backend
      @owner = owner
      @position = position
      @resizable = resizable
      @own_size = own_size
      @title = title
      @frame = ::Wx::Frame.new( nil, title: title, size: [ width, height ], style: frame_style( resizable ) )
      @panels = []
      @labels = []
      @tables = []
      @frame.evt_close { |event| closing( event ) }
      @frame.evt_size { |event| resized( event ) }
      @frame.evt_activate { |event| activated( event ) }
    end

    #
    # The engine, for warnings.
    #
    def engine
      return @backend.engine
    end

    #
    # Is the window open?
    #
    def open?
      return !@frame.nil?
    end

    #
    # Add a panel to the parent (a panel view, or nil for the window:
    # its content).
    #
    def add_panel( parent, settings )
      if parent
        panel = WxPanelView.new( self, parent.container, settings, parent.indent )
        parent.add_item( panel.wx, settings, expand: parent.fill_across?( settings ) )
      else
        panel = WxPanelView.new( self, @frame, settings, 0 )
      end
      @panels << panel
      return panel
    end

    #
    # Add a label to the parent.
    #
    def add_label( parent, settings )
      label = WxLabelView.new( self, parent, settings )
      @labels << label
      return label
    end

    #
    # Add a button to the parent; a click runs the block (in gloo).
    #
    def add_button( parent, settings, &on_click )
      return WxLinkView.new( self, parent, settings, &on_click ) if settings[ :look ] == 'link'

      return WxButtonView.new( self, parent, settings, &on_click )
    end

    #
    # Add a link to the parent; a click runs the block (in gloo).
    #
    def add_link( parent, settings, &on_click )
      return WxLinkView.new( self, parent, settings, &on_click )
    end

    #
    # Add an image to the parent; a click runs the block (in gloo).
    #
    def add_image( parent, settings, &on_click )
      return WxImageView.new( self, parent, settings, &on_click )
    end

    #
    # Add a table to the parent, for its owner ([table_view]).
    #
    def add_table( parent, settings, owner )
      table = WxTableView.new( self, parent, settings, owner )
      @tables << table
      return table
    end

    #
    # Add a field to the parent, for its owner ([field]).
    #
    def add_field( parent, settings, owner )
      return WxFieldView.new( self, parent, settings, owner )
    end

    #
    # Add a checkbox to the parent, for its owner ([checkbox]).
    #
    def add_checkbox( parent, settings, owner )
      return WxCheckboxView.new( self, parent, settings, owner )
    end

    #
    # Add a drop-down to the parent, for its owner ([choice]).
    #
    def add_choice( parent, settings, owner )
      return WxChoiceView.new( self, parent, settings, owner )
    end

    #
    # Add a date picker to the parent, for its owner ([date_picker]).
    #
    def add_date_picker( parent, settings, owner )
      return WxDatePickerView.new( self, parent, settings, owner )
    end

    #
    # Add a picker to the parent, for its owner ([picker]).
    #
    def add_picker( parent, settings, owner )
      return WxPickerView.new( self, parent, settings, owner )
    end

    #
    # A picker's list is opening: another one still open in this window
    # is cancelled.
    #
    def list_opening( picker )
      cancel_list
      @open_list = picker
    end

    #
    # A picker's list has closed.
    #
    def list_closed( picker )
      @open_list = nil if @open_list.equal?( picker )
    end

    #
    # Cancel the picker's list that's open. True if there was one.
    # closing: this window is going too.
    #
    def cancel_list( closing: false )
      return false unless @open_list

      @open_list.cancel_list( closing: closing )
      return true
    end

    #
    # How many screen pixels to a point: 2 on a Retina screen.
    #
    def scale
      return @frame.get_content_scale_factor
    end

    #
    # How wide wrapped text in the panel can be: the window's width,
    # less the padding and frames around it.
    #
    def wrap_width( panel )
      return [ @frame.get_client_size.width - panel.indent, 40 ].max
    end

    #
    # Lay the window out again, after something in it changed: the
    # frame, then each panel, outside in.
    #
    def relayout
      return unless @frame

      @frame.layout
      @panels.each do |panel|
        panel.place_group
        panel.wx.layout
      end
    end

    #
    # Show the window, at its position or centred, and draw it now: the
    # script that opened it may go on to something slow. The owner hears
    # it's shown once that script has finished.
    #
    def show
      relayout
      limit_size
      @position ? @frame.move( @position ) : @frame.centre
      @frame.show
      @backend.draw_now( @frame )
      @backend.window_activated( self )
      ::Wx.get_app.call_after { @backend.run_gloo { @owner.view_shown } if open? }
    end

    #
    # Where the window is, or nil while it fills the screen.
    #
    def place
      return nil if @frame.nil? || @frame.is_full_screen

      at = @frame.get_position
      size = @frame.get_size
      return { x: at.x, y: at.y, width: size.width, height: size.height }
    end

    #
    # Bring the window to the front.
    #
    def to_front
      return unless @frame

      @frame.raise_window
      @backend.window_activated( self )
      @backend.run_gloo { @owner.view_activated }
    end

    #
    # The window's settings changed while it's open (its title).
    #
    def update( settings )
      return unless @frame

      @title = settings[ :title ] if settings.key?( :title )
      @modified = settings[ :modified ] if settings.key?( :modified )
      show_title
    end

    #
    # Close the window, the same way its close button does.
    #
    def close
      @frame&.close
    end


    private

    #
    # Set the smallest the window can be made: what its controls need,
    # with a line for text that wraps and a few rows of a table, or the size it asks for if that's
    # less. One remembered smaller than that is made bigger.
    #
    def limit_size
      return unless @resizable && @panels.any?

      needed = needed_size
      least = ::Wx::Size.new( [ needed.width, @own_size[ :width ] ].min, [ needed.height, @own_size[ :height ] ].min )
      @frame.set_min_size( least )
      size = @frame.get_size
      return if size.width >= least.width && size.height >= least.height

      @frame.set_size( ::Wx::Size.new( [ size.width, least.width ].max, [ size.height, least.height ].max ) )
      relayout
    end

    #
    # How big the window has to be to show its controls whole.
    #
    def needed_size
      small = @labels + @tables
      small.each( &:hold_small )
      # Each panel works out its size again, inside out.
      @panels.reverse_each { |panel| panel.wx.invalidate_best_size }
      needed = @panels.first.least_size
      return @frame.client_to_window_size( needed )
    ensure
      small.each( &:let_go )
      @panels.reverse_each { |panel| panel.wx.invalidate_best_size }
    end

    #
    # Show the title, and whether there are unsaved changes: on a Mac a
    # dot in the close button, elsewhere a * before the title.
    #
    def show_title
      return @frame.set_title( @modified ? "*#{@title}" : @title ) unless WxMenus.mac?

      @frame.set_title( @title )
      @frame.osx_set_modified( @modified == true )
    end

    #
    # The frame's style: resizable or not.
    #
    def frame_style( resizable )
      return ::Wx::DEFAULT_FRAME_STYLE if resizable

      return ::Wx::DEFAULT_FRAME_STYLE & ~( ::Wx::RESIZE_BORDER | ::Wx::MAXIMIZE_BOX )
    end

    #
    # The window was resized: wx lays it out; then wrapped text is
    # wrapped to the new width.
    #
    def resized( event )
      event.skip
      return if @labels.empty?

      ::Wx.get_app.call_after do
        next unless open?

        @labels.each( &:rewrap )
        relayout
      end
    end

    #
    # The window came to the front (or went behind another): the owner
    # hears it's in front.
    #
    def activated( event )
      event.skip
      return unless event.get_active && open?

      @backend.window_activated( self )
      @backend.run_gloo { @owner.view_activated }
    end

    #
    # The window is closing (its close button, close). If the owner says
    # it can't yet, it stays. Otherwise the owner hears
    # closing while the window is still there, then it's gone, then
    # closed. Not twice.
    #
    def closing( event )
      return unless @frame

      may_close = false
      @backend.run_gloo { may_close = @owner.may_close? }
      return event.can_veto && event.veto unless may_close

      @backend.run_gloo { @owner.view_closing }
      cancel_list( closing: true )
      frame = @frame
      @frame = nil
      @backend.window_gone( self )
      frame.destroy
      @backend.run_gloo { @owner.view_closed }
    end

  end

end
