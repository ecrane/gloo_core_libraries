#
# Shim to allow `require 'gloo-desktop'`
#
# This file is loaded when someone does `require 'gloo-desktop'`
#
require 'desktop_backend'
require 'desktop_prompt'
require 'desktop_script'
require 'desktop_errors'
require 'desktop_binding'
require 'desktop_control'
require 'desktop_style'
require 'desktop_bindings'
require 'desktop_places'
require 'desktop_app'
require 'desktop_window'
require 'desktop_saving'
require 'desktop_document'
require 'desktop_panel'
require 'desktop_label'
require 'desktop_button'
require 'desktop_image'
require 'desktop_link'
require 'desktop_table_view'
require 'desktop_input'
require 'desktop_options'
require 'desktop_field'
require 'desktop_checkbox'
require 'desktop_choice'
require 'desktop_date_picker'
require 'desktop_pick_list'
require 'desktop_picker'
require 'desktop_shortcut'
require 'desktop_menu_part'
require 'desktop_menu_bar'
require 'desktop_menu'
require 'desktop_menu_item'
require 'desktop_divider'

#
# Registers the extension.
#
class DesktopInit < Gloo::Plugin::Base

  #
  # A presenter: an app uses only one of web, cli and desktop, so
  # gloo (7.5) won't load this one while another is loaded.
  #
  def self.presenter?
    return true
  end

  #
  # Register verbs and objects.
  #
  def register( callback )
    callback.register_obj( DesktopApp )
    callback.register_obj( DesktopWindow )
    callback.register_obj( DesktopDocument )
    callback.register_obj( DesktopPanel )
    callback.register_obj( DesktopLabel )
    callback.register_obj( DesktopButton )
    callback.register_obj( DesktopImage )
    callback.register_obj( DesktopLink )
    callback.register_obj( DesktopTableView )
    callback.register_obj( DesktopField )
    callback.register_obj( DesktopCheckbox )
    callback.register_obj( DesktopChoice )
    callback.register_obj( DesktopDatePicker )
    callback.register_obj( DesktopPicker )
    callback.register_obj( DesktopMenuBar )
    callback.register_obj( DesktopMenu )
    callback.register_obj( DesktopMenuItem )
    callback.register_obj( DesktopDivider )
  end

end
