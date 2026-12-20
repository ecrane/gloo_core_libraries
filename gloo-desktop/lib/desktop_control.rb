# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What every control in a window shares ([panel], [label], [button],
# [image], [link]): being shown or hidden (visible, tell … to hide /
# show), enabled, stretch. Included in the control's class, which
# defines:
#   make_view( window_view, parent )  add itself to the window's view
#   view_settings                     its settings, as the backend
#                                     wants them
#   FOLLOWED                          the settings it follows while its
#                                     window is open (visible is
#                                     always followed)
#
# Its view_settings include visible: (see visible?), and its messages
# include hide and show (CONTROL_MESSAGES).
# A control builds its view when its window opens and forgets it when
# the window closes. While the window is open, a change to one of its
# own followed settings (put into a label's text, an image's path)
# updates the view at once: the desktop hears the change
# (DesktopApp#value_changed) and calls setting_changed.
#

module DesktopControl

  STRETCH = 'stretch'.freeze
  ENABLED = 'enabled'.freeze
  VISIBLE = 'visible'.freeze

  # The messages every control receives.
  CONTROL_MESSAGES = %w[hide show].freeze

  HIDDEN_ERR = 'Could not click %s: it is hidden.'.freeze

  #
  # The control's view in the backend, while its window is open.
  #
  attr_reader :view

  #
  # Does the control take the leftover space in its panel?
  #
  def stretch?
    return find_child_value( STRETCH ) == true
  end

  #
  # Is the control shown? Yes, unless visible is false.
  #
  def visible?
    return find_child_value( VISIBLE ) != false
  end

  #
  # Is the control on screen as far as gloo knows: it and every panel
  # it's in are visible? A hidden panel hides what's in it.
  #
  def shown?
    o = self
    while o
      return false if o.is_a?( DesktopControl ) && !o.visible?

      o = o.parent
    end
    return true
  end

  #
  # Hide the control (sets visible). A hidden control takes no space;
  # a hidden panel hides everything in it.
  #
  def msg_hide
    put_setting VISIBLE, false
  end

  #
  # Show the control again.
  #
  def msg_show
    put_setting VISIBLE, true
  end

  #
  # Is the control enabled? Yes, unless enabled is false.
  #
  def enabled?
    return find_child_value( ENABLED ) != false
  end

  #
  # As the window starts to open, after on_open and before any view is
  # built: a control that makes or sets children others may bind to
  # (a table's shown_count) does it here. Nothing for most controls.
  #
  def prepare
  end

  #
  # Add the control to the window's view, inside the parent (a panel's
  # view, or nil for the window). Every control made is added to built,
  # so it can forget its view when the window closes.
  #
  def build_view( window_view, parent, built )
    @view = make_view( window_view, parent )
    built << self
  end

  #
  # The window has closed: forget the view.
  #
  def forget_view
    @view = nil
  end

  #
  # The settings the control follows while its window is open: visible,
  # and its class's FOLLOWED. Any of them can be an alias to another
  # object, which it then follows too (DesktopBindings).
  #
  def followed_settings
    return [ VISIBLE, *self.class::FOLLOWED ]
  end

  #
  # One of the control's settings changed while its window is open (its
  # own, or what one points to): update the view, if it's a setting the
  # control follows.
  #
  def setting_changed( name )
    return unless @view
    return unless followed_settings.include?( name )

    @view.update( view_settings )
  end


  private

  #
  # Set a boolean setting (enabled, visible) from a message, adding the
  # child if it isn't there. Either way the change is announced (a new
  # child already in its place, gloo 7.6), so an open control follows it.
  #
  def put_setting( name, value )
    child = find_child( name )
    if child
      child.set_value( value )
    else
      @engine.factory.create_bool( name, value, self )
    end
  end

  #
  # A text setting that must be one of the choices: the value, or the
  # default if it's blank. One that isn't a choice is warned about, and
  # the default is used.
  #
  def choice_setting( name, choices, default )
    value = find_child_value( name ).to_s.strip
    return default if value.empty?
    return value if choices.include?( value )

    @engine.warn "#{pn}: '#{value}' is not a #{name} (#{choices.join( ', ' )}); using #{default}."
    return default
  end

  #
  # A size in pixels: the child's value, or the default if it's missing
  # or less than 0.
  #
  def pixels_setting( name, default )
    child = find_child( name )
    return default unless child

    value = child.value.to_i
    return value.negative? ? default : value
  end

end
