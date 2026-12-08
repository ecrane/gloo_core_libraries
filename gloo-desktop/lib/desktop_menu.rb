# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A menu: [menu]. On the menu bar, or among another menu's items as a
# sub-menu. Its items are menu items, dividers and sub-menus, in order.
#

class DesktopMenu < Gloo::Core::Obj

  include DesktopMenuPart

  KEYWORD = 'menu'.freeze
  KEYWORD_SHORT = 'menu'.freeze
  TITLE = 'title'.freeze

  # The settings followed while the desktop is running.
  FOLLOWED = [ TITLE, ENABLED ].freeze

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
  # The menu's title: the title child, or the menu's name.
  #
  def title_value
    title = find_child_value( TITLE ).to_s
    return title.empty? ? name : title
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
    fac.create_string TITLE, '', self
    fac.create_can ITEMS, self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + %w[enable disable]
  end


  # ---------------------------------------------------------------------
  #    The menus
  # ---------------------------------------------------------------------

  #
  # The menu and its items, as the backend wants them.
  #
  def menu_spec( parts )
    return {
      kind: :menu,
      owner: self,
      title: title_value,
      enabled: enabled?,
      items: items_spec( parts )
    }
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
      :description => 'A menu, on the menu bar or among another menu\'s items (a sub-menu).',
      :children => [
        '{title} (string) — the menu\'s title. Blank means the menu\'s name.',
        '{items} (container) — menu items, dividers and sub-menus, in order. An alias to one of them works too.',
        '{enabled} (boolean) — can its items be chosen? Missing means yes.'
      ],
      :messages => [
        'disable — Disable the menu and everything in it (sets enabled).',
        'enable — Enable it again.'
      ],
      :errors => [
        'A warning for an item that is not a menu, menu item or divider ({item} is not a menu, menu item or divider, so it is not shown.)'
      ],
      :notes => 'While the desktop is running, a change to title or enabled shows at once.',
      :examples => <<~EXAMPLES.strip
        scriptorium [menu] :
          title [string] : Scriptorium
          items [can] :
            info [mitem] :
              label [string] : Info
              shortcut [string] : Cmd+I
              do [script] :
                tell info to open
            div1 [divider] :
            more [menu] :
              title [string] : More
              items [can] :
                ...
      EXAMPLES
    }
  end

end
