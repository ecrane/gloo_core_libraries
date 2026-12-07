#
# Shim to allow `require 'gloo-desktop'`
#
# This file is loaded when someone does `require 'gloo-desktop'`
#
require 'desktop_backend'
require 'desktop_prompt'
require 'desktop_app'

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
  end

end
