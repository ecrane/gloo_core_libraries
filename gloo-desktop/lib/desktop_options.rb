# Author::    Eric Crane  (mailto:eric.crane@mac.com)
# Copyright:: Copyright (c) 2026 Eric Crane.  All rights reserved.
#
# What the controls that pick from a list share: reading their options.
# Included in the control's class.
#
#   options   the list: a container, each child's name shown and its
#             value stored (as in gloo-cli's [select]); or an alias to
#             one, or to an array, whose items are both shown and stored
#

module DesktopOptions

  OPTIONS = 'options'.freeze

  #
  # The options, in order: [ text shown, value stored ] for each. None if
  # options is missing or isn't found.
  #
  def option_list
    list = find_child( OPTIONS ) ? find_child_resolve_alias( OPTIONS ) : nil
    return [] unless list
    # An array's items have no names of their own.
    return list.children.map { |o| [ o.value.to_s, o.value.to_s ] } if list.is_a?( Gloo::Objs::Array )

    return list.children.map { |o| [ o.name.tr( '_', ' ' ), o.value.to_s ] }
  end

  #
  # The position of the option with the value, or nil.
  #
  def option_index( value )
    return option_list.index { |_text, stored| stored == value }
  end

end
