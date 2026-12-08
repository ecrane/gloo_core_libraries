# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Menu shortcuts, written as they look on a Mac (Design Q8): Cmd+O,
# Shift+Cmd+S, Ctrl+Tab. gloo-desktop translates them for each
# platform:
#
#   Written  Mac                       Windows / Linux
#   Cmd      Command                   Ctrl
#   Ctrl     Control (the real one)    Ctrl
#   Alt      Option                    Alt
#   Shift    Shift                     Shift
#
# The key is a letter, digit or punctuation mark (which needs a
# modifier, so typing isn't taken), F1 to F24, or a named key: Enter,
# Tab, Space, Esc, Delete, Backspace, Up, Down, Left, Right, Home, End,
# PageUp, PageDown. Case doesn't matter.
#
# DesktopShortcut.parse gives a plain hash for the backend, or nil
# (with a warning) for one it can't use.
#

module DesktopShortcut

  MODIFIERS = %w[cmd ctrl alt shift].freeze

  NAMED_KEYS = {
    'enter' => 'Enter', 'return' => 'Enter', 'tab' => 'Tab', 'space' => 'Space',
    'esc' => 'Esc', 'escape' => 'Esc', 'delete' => 'Delete', 'backspace' => 'Backspace',
    'up' => 'Up', 'down' => 'Down', 'left' => 'Left', 'right' => 'Right',
    'home' => 'Home', 'end' => 'End', 'pageup' => 'PageUp', 'pagedown' => 'PageDown'
  }.freeze

  FUNCTION_KEY = /\Af([1-9]|1[0-9]|2[0-4])\z/i
  PLAIN_KEY = /\A[[:graph:]]\z/

  BAD_SHORTCUT_WARN = "%s: '%s' is not a shortcut (eg. Cmd+O, Shift+Cmd+S, F5); left out.".freeze

  #
  # The shortcut as { key:, cmd:, ctrl:, alt:, shift: }, nil for none
  # (blank), or nil with a warning for one that can't be used.
  #
  def self.parse( engine, owner, text )
    text = text.to_s.strip
    return nil if text.empty?

    result = read( text )
    engine.warn format( BAD_SHORTCUT_WARN, owner.pn, text ) unless result
    return result
  end

  #
  # Read the shortcut, or nil if it can't be read.
  #
  def self.read( text )
    # A trailing + is the plus key (Cmd++).
    parts = text.end_with?( '++' ) ? text[ 0..-3 ].split( '+' ) + [ '+' ] : text.split( '+' )
    parts = parts.map( &:strip )
    return nil if parts.empty? || parts.any?( &:empty? )

    key = key_name( parts.pop )
    return nil unless key

    result = { key: key, cmd: false, ctrl: false, alt: false, shift: false }
    parts.each do |mod|
      mod = mod.downcase
      return nil unless MODIFIERS.include?( mod ) && !result[ mod.to_sym ]

      result[ mod.to_sym ] = true
    end
    return nil if needs_modifier?( key ) && !modified?( result )

    return result
  end

  #
  # The key's name, or nil if it isn't a key.
  #
  def self.key_name( key )
    return key.upcase if key.match?( FUNCTION_KEY )
    return NAMED_KEYS[ key.downcase ] if NAMED_KEYS.key?( key.downcase )
    return key.upcase if key.match?( PLAIN_KEY )

    return nil
  end

  #
  # Does a key need a modifier? A plain one does, or it would take
  # typing.
  #
  def self.needs_modifier?( key )
    return key.length == 1
  end

  #
  # Has the shortcut got a modifier other than Shift?
  #
  def self.modified?( shortcut )
    return shortcut[ :cmd ] || shortcut[ :ctrl ] || shortcut[ :alt ]
  end

  #
  # The shortcut written back the Mac way, for messages and tests.
  #
  def self.to_s( shortcut )
    mods = %i[ctrl alt shift cmd].select { |m| shortcut[ m ] }.map { |m| m.to_s.capitalize }
    return ( mods + [ shortcut[ :key ] ] ).join( '+' )
  end

end
