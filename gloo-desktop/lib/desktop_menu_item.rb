# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A menu item: [menu_item] (short mitem). Chosen from its menu, or by
# its shortcut, it runs do. `tell … to click` chooses it from a script
# (or a test) the same way.
#

class DesktopMenuItem < Gloo::Core::Obj

  include DesktopScript
  include DesktopMenuPart
  include DesktopErrors

  KEYWORD = 'menu_item'.freeze
  KEYWORD_SHORT = 'mitem'.freeze
  LABEL = 'label'.freeze
  SHORTCUT = 'shortcut'.freeze
  DO = 'do'.freeze

  # The settings followed while the desktop is running.
  FOLLOWED = [ LABEL, SHORTCUT, ENABLED ].freeze

  NOT_RUNNING_ERR = "Could not click %s: the desktop isn't running.".freeze
  DISABLED_ERR = 'Could not click %s: it is disabled.'.freeze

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
  # The item's label: the label child, or the item's name.
  #
  def label_value
    label = find_child_value( LABEL ).to_s
    return label.empty? ? name : label
  end

  #
  # Can the item be chosen: it and the menus it's in are enabled?
  #
  def choosable?
    o = self
    while o
      return false if o.respond_to?( :enabled? ) && !o.enabled?

      o = o.parent
    end
    return true
  end

  #
  # The item has been chosen (its menu, its shortcut, click): do runs.
  #
  def chosen
    run_desktop_script DO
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
    fac.create_string LABEL, '', self
    fac.create_string SHORTCUT, '', self
    fac.create_script DO, '', self
  end


  # ---------------------------------------------------------------------
  #    Messages
  # ---------------------------------------------------------------------

  #
  # Get a list of message names that this object receives.
  #
  def self.messages
    return super + %w[click enable disable]
  end

  #
  # Choose the item, as a person would: do runs. An error if the
  # desktop isn't running, or the item (or a menu it's in) is disabled.
  #
  def msg_click
    desktop = DesktopApp.running( @engine )
    return failed( format( NOT_RUNNING_ERR, pn ) ) unless desktop
    return failed( format( DISABLED_ERR, pn ) ) unless choosable?

    desktop.backend.choose( self )
  end


  # ---------------------------------------------------------------------
  #    The menus
  # ---------------------------------------------------------------------

  #
  # The item, as the backend wants it. The item itself goes too: the
  # backend gives it back when it's chosen.
  #
  def menu_spec( _parts )
    return {
      kind: :item,
      owner: self,
      label: label_value,
      shortcut: DesktopShortcut.parse( @engine, self, find_child_value( SHORTCUT ) ),
      enabled: enabled?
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
      :description => 'An item in a menu. Chosen from the menu, or by its shortcut, it runs do.',
      :children => [
        '{label} (string) — the text shown. Blank means the item\'s name.',
        '{shortcut} (string) — a keyboard shortcut, written as on a Mac: Cmd+O, Shift+Cmd+S, Alt+F4, F5. ' \
          'Cmd is Command on a Mac and Ctrl on Windows and Linux; Ctrl is the real Control key. See Notes.',
        '{do} (script) — run when the item is chosen.',
        '{enabled} (boolean) — can it be chosen? Missing means yes.'
      ],
      :messages => [
        'click — Choose the item, as a person would: do runs. For tests and scripts.',
        'disable — Disable the item, so it can\'t be chosen (sets enabled).',
        'enable — Enable it again.'
      ],
      :errors => [
        "Could not click {item}: the desktop isn't running.",
        'Could not click {item}: it is disabled. (It, or a menu it is in, is disabled.)',
        "A warning for a shortcut that can't be used ({item}: '{shortcut}' is not a shortcut (eg. Cmd+O, Shift+Cmd+S, F5); left out.)"
      ],
      :notes => 'Shortcut modifiers: Cmd, Ctrl, Alt (Option on a Mac), Shift, in any order and any case. ' \
                'The key: a letter, digit or punctuation mark (with Cmd, Ctrl or Alt, so typing isn\'t taken), F1 to F24, ' \
                'or Enter, Tab, Space, Esc, Delete, Backspace, Up, Down, Left, Right, Home, End, PageUp, PageDown. ' \
                'While the desktop is running, a change to label, shortcut or enabled shows in the menu at once. ' \
                'Scripts that act on whichever window is in front use the desktop\'s front_window.',
      :examples => <<~EXAMPLES.strip
        info [mitem] :
          label [string] : Info
          shortcut [string] : Cmd+I
          do [script] :
            tell info to open
      EXAMPLES
    }
  end

end
