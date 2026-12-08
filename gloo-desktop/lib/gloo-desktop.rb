#
# Shim to allow `require 'gloo-desktop'`
#
# This file is loaded when someone does `require 'gloo-desktop'`
#
require 'desktop_backend'
require 'desktop_prompt'
require 'desktop_script'
require 'desktop_app'
require 'desktop_window'
require 'desktop_panel'
require 'desktop_label'
require 'desktop_button'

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
    callback.register_obj( DesktopPanel )
    callback.register_obj( DesktopLabel )
    callback.register_obj( DesktopButton )
  end

end
