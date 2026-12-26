lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

# Read the version from the VERSION file
version = File.read(File.expand_path("lib/VERSION", __dir__)).strip

Gem::Specification.new do |spec|
  spec.name          = 'gloo-desktop'
  spec.version       = version
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo core library. Native desktop apps.}
  spec.description   = %q{Adds native desktop apps to Gloo, drawn with wxRuby3.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'
  # wxRuby3's ready-built packages are only for the latest Ruby.
  spec.required_ruby_version = '>= 4.0'

  spec.metadata["gloo.type"] = "core-library"
  spec.metadata["documentation_uri"] = "https://github.com/ecrane/gloo"

  spec.files = [
    "README.md",
    "lib/gloo-desktop.rb",
    "lib/desktop_app.rb",
    "lib/desktop_places.rb",
    "lib/desktop_window.rb",
    "lib/desktop_document.rb",
    "lib/desktop_saving.rb",
    "lib/desktop_binding.rb",
    "lib/desktop_panel.rb",
    "lib/desktop_label.rb",
    "lib/desktop_button.rb",
    "lib/desktop_image.rb",
    "lib/desktop_link.rb",
    "lib/desktop_table_view.rb",
    "lib/desktop_field.rb",
    "lib/desktop_checkbox.rb",
    "lib/desktop_choice.rb",
    "lib/desktop_date_picker.rb",
    "lib/desktop_pick_list.rb",
    "lib/desktop_picker.rb",
    "lib/desktop_input.rb",
    "lib/desktop_options.rb",
    "lib/desktop_control.rb",
    "lib/desktop_style.rb",
    "lib/desktop_bindings.rb",
    "lib/desktop_shortcut.rb",
    "lib/desktop_menu_part.rb",
    "lib/desktop_menu_bar.rb",
    "lib/desktop_menu.rb",
    "lib/desktop_menu_item.rb",
    "lib/desktop_divider.rb",
    "lib/desktop_script.rb",
    "lib/desktop_errors.rb",
    "lib/desktop_prompt.rb",
    "lib/desktop_backend.rb",
    "lib/desktop_backend/wx_backend.rb",
    "lib/desktop_backend/wx_views.rb",
    "lib/desktop_backend/wx_picker.rb",
    "lib/desktop_backend/wx_menus.rb",
    "lib/desktop_backend/fake_backend.rb",
    "lib/desktop_backend/fake_views.rb"
  ]

  spec.require_paths = ['lib']

  # gloo 7.5: app objects and the running app, the clock and its
  # turns, value changes, one presenter per app.
  spec.add_dependency 'gloo', '>= 7.8'
  # The toolkit. Only the wx backend loads it, when the desktop starts.
  spec.add_dependency 'wxruby3', '>= 2.0'

  #
  # Development Dependencies
  #
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  spec.add_development_dependency 'rake', '~> 13.0', '>= 13.0.1'
end
