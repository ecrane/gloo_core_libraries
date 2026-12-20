# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Binding through an alias (Design Q8, "Controls point at data"): a
# setting a window or control follows (a label's text, a button's
# enabled, a window's title) can be an alias to another object. It
# shows that object's value, and follows it when it changes:
#
#   count [label] :
#     text [alias] : books.catalog.content.elements.table.shown_count
#
# When a window opens, each followed setting that's an alias is noted:
# its target → (window or control, setting). A change to the target then
# updates the one that follows it, as a change to its own setting does.
# Re-pointing the alias notes the new target. A target that isn't found
# shows blank, with a warning. Forgotten when the window closes.
#
# Menus aren't bound: they're rebuilt on their own path (menu parts).
#

class DesktopBindings

  NOT_FOUND_WARN = '%s: its %s shows blank. %s'.freeze

  #
  # Set up the bindings for a desktop app's engine.
  #
  def initialize( engine )
    @engine = engine
    # target → [ [ owner, setting ] … ], by identity
    @followers = {}.compare_by_identity
    # owner → its window, for every window and control on screen
    @windows = {}.compare_by_identity
  end

  #
  # A window has opened: note the bindings of it and its controls.
  #
  def window_opened( window )
    [ window, *window.controls ].each do |owner|
      @windows[ owner ] = window
      owner.followed_settings.each { |setting| bind( owner, setting ) }
    end
  end

  #
  # A window has closed: forget the bindings of it and its controls.
  #
  def window_closed( window )
    @windows.delete_if { |_owner, w| w.equal?( window ) }
    @followers.each_value do |list|
      list.reject! { |owner, _setting| !@windows.key?( owner ) }
    end
    @followers.delete_if { |_target, list| list.empty? }
  end

  #
  # An object's value changed. If an open window or control follows it
  # through an alias, update that one. If it's an alias that one of them
  # follows, it was pointed somewhere new: follow the new target.
  #
  def value_changed( obj )
    @followers[ obj ]&.dup&.each { |owner, setting| owner.setting_changed( setting ) }

    owner = obj.parent
    return unless owner && @windows.key?( owner )
    return unless owner.followed_settings.include?( obj.name )

    unbind( owner, obj.name )
    bind( owner, obj.name )
  end

  #
  # How many bindings there are now (for tests).
  #
  def count
    return @followers.values.sum( &:size )
  end


  private

  #
  # If the owner's setting is an alias, follow its target. One that
  # isn't found warns; a blank one (nothing yet) doesn't.
  #
  def bind( owner, setting )
    link = owner.find_child( setting )
    return unless alias?( link )

    path = link.value.to_s.strip
    return if path.empty?

    target = Gloo::Objs::Alias.resolve_alias( @engine, link )
    unless target
      return @engine.warn( format( NOT_FOUND_WARN, owner.pn, setting, Gloo::Core::NotFound.object( path ) ) )
    end

    ( @followers[ target ] ||= [] ) << [ owner, setting ]
  end

  #
  # Stop following the target of the owner's setting.
  #
  def unbind( owner, setting )
    @followers.each_value do |list|
      list.reject! { |o, s| o.equal?( owner ) && s == setting }
    end
    @followers.delete_if { |_target, list| list.empty? }
  end

  #
  # Is the object an alias?
  #
  def alias?( obj )
    return obj&.type_display == Gloo::Objs::Alias.typename
  end

end
