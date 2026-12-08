# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What the parts of the menu bar share ([menu_bar], [menu],
# [menu_item], [divider]): enabled or not, and while the desktop is
# running, a change to one of their FOLLOWED settings (a label, enabled)
# shows in the menus at once (DesktopApp#value_changed calls
# setting_changed).
#

module DesktopMenuPart

  ENABLED = 'enabled'.freeze
  ITEMS = 'items'.freeze

  NOT_A_MENU_PART_WARN = '%s is not a menu, menu item or divider, so it is not shown.'.freeze

  #
  # Is it enabled? Yes, unless enabled is false.
  #
  def enabled?
    return find_child_value( ENABLED ) != false
  end

  #
  # One of its own settings changed while the desktop is running:
  # the menus are made again.
  #
  def setting_changed( name )
    return unless self.class::FOLLOWED.include?( name )

    DesktopApp.running( @engine )&.refresh_menus
  end

  #
  # Enable it.
  #
  def msg_enable
    put_enabled true
  end

  #
  # Disable it.
  #
  def msg_disable
    put_enabled false
  end

  #
  # The menu parts in a container of items (a menu bar's menus, a
  # menu's items), aliases followed, each with its spec for the
  # backend. Anything else is warned about and left out. Every part is
  # added to parts, so the desktop follows its settings.
  #
  def items_spec( parts )
    container = find_child( ITEMS )
    return [] unless container

    return container.children.filter_map do |child|
      part = Gloo::Objs::Alias.resolve_alias( @engine, child )
      if part.respond_to?( :menu_spec )
        parts << part
        part.menu_spec( parts )
      else
        @engine.warn format( NOT_A_MENU_PART_WARN, child.pn )
        nil
      end
    end
  end


  private

  #
  # Set enabled, adding the child if it isn't there; the menus follow.
  #
  def put_enabled( value )
    child = find_child( ENABLED )
    if child
      child.set_value( value )
    else
      @engine.factory.create_bool( ENABLED, value, self )
      setting_changed( ENABLED )
    end
  end

end
