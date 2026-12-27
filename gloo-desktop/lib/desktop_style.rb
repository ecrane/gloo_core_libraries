# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# Text styles (Design Q8): a control's `style [alias]` points at a
# plain [can], usually in the app's styles file, so a style is changed
# in one place:
#
#   styles [can] :
#     title [can] :
#       size [int] : 16
#       weight [string] : bold
#
#   name [label] :
#     style [alias] : styles.title
#
# The children read: font (a typeface's name, like Georgia), size (points), weight, italic, underline, color (a
# name like gray, or #rrggbb), align (left, center, right). No style,
# or a setting left out, means normal system text.
#
# DesktopStyle.for( engine, control ) works it out as a plain hash for the
# backend, with only the settings given, warning about any it can't
# use.
#

module DesktopStyle

  STYLE = 'style'.freeze
  FONT = 'font'.freeze
  SIZE = 'size'.freeze
  WEIGHT = 'weight'.freeze
  ITALIC = 'italic'.freeze
  UNDERLINE = 'underline'.freeze
  COLOR = 'color'.freeze
  ALIGN = 'align'.freeze

  WEIGHTS = %w[light normal medium semibold bold heavy].freeze
  ALIGNS = %w[left center right].freeze
  HEX_COLOR = /\A#\h{6}\z/

  NOT_A_STYLE_WARN = '%s: its style is not a container of style settings; using normal text.'.freeze
  BAD_SETTING_WARN = "%s: '%s' is not a %s (%s); left out.".freeze
  BAD_COLOR_WARN = "%s: '%s' is not a color (a name like gray, or #rrggbb); left out.".freeze

  #
  # The control's style as a hash ({} for none), from its style child.
  #
  def self.for( engine, control )
    return {} unless control.find_child( STYLE )

    style = control.find_child_resolve_alias( STYLE )
    unless style && !style.children.empty?
      engine.warn format( NOT_A_STYLE_WARN, control.pn )
      return {}
    end

    return read( engine, control, style )
  end

  #
  # Read the style's settings, leaving out any it can't use.
  #
  def self.read( engine, control, style )
    result = {}
    font = style.find_child_value( FONT ).to_s.strip
    result[ :font ] = font unless font.empty?
    size = style.find_child_value( SIZE )
    result[ :size ] = size.to_i if size.to_i.positive?
    add_choice( result, engine, control, style, WEIGHT, WEIGHTS )
    add_choice( result, engine, control, style, ALIGN, ALIGNS )
    result[ :italic ] = true if style.find_child_value( ITALIC ) == true
    # A link is underlined unless its style says not.
    underline = style.find_child_value( UNDERLINE )
    result[ :underline ] = underline if [ true, false ].include?( underline )
    add_color( result, engine, control, style )
    return result
  end

  #
  # Add a setting that must be one of the choices.
  #
  def self.add_choice( result, engine, control, style, name, choices )
    value = style.find_child_value( name ).to_s.strip
    return if value.empty?
    return result[ name.to_sym ] = value if choices.include?( value )

    engine.warn format( BAD_SETTING_WARN, control.pn, value, name, choices.join( ', ' ) )
  end

  #
  # Add the color: a name (the backend knows which names it has) or
  # #rrggbb.
  #
  def self.add_color( result, engine, control, style )
    value = style.find_child_value( COLOR ).to_s.strip
    return if value.empty?
    return engine.warn( format( BAD_COLOR_WARN, control.pn, value ) ) if value.start_with?( '#' ) && !value.match?( HEX_COLOR )

    result[ :color ] = value
  end

end
