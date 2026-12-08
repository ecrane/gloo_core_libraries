# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# A divider: [divider]. A line between items in a menu.
#

class DesktopDivider < Gloo::Core::Obj

  KEYWORD = 'divider'.freeze
  KEYWORD_SHORT = 'divider'.freeze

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
  # The divider, as the backend wants it.
  #
  def menu_spec( _parts )
    return { kind: :divider }
  end

  #
  # Get the object's documentation data.
  #
  def self.doc_data
    {
      :name => KEYWORD,
      :shortcut => KEYWORD_SHORT,
      :description => 'A line between items in a menu.',
      :examples => <<~EXAMPLES.strip
        items [can] :
          books [mitem] :
          div1 [divider] :
          info [mitem] :
      EXAMPLES
    }
  end

end
