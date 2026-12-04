
lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

# Read the version from the VERSION file
version = File.read(File.expand_path("lib/VERSION", __dir__)).strip

Gem::Specification.new do |spec|
  spec.name          = 'gloo-cli'
  spec.version       = version
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo core library. CLI support.}
  spec.description   = %q{Adds CLI support to Gloo.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 4.0'

  spec.metadata["gloo.type"] = "core-library"
  spec.metadata["documentation_uri"] = "https://github.com/ecrane/gloo"

  spec.files = [
    "README.md",
    "lib/gloo-cli.rb",
    "lib/cli_colorize.rb",
    "lib/cli_confirm.rb",
    "lib/menu.rb",
    "lib/menu_item.rb",
    "lib/prompt.rb",
    "lib/shell_runner.rb",
    "lib/shell.rb",
    "lib/shell_context.rb",
    "lib/command.rb",
    "lib/command_node.rb",
    "lib/select.rb"
  ]

  spec.require_paths = ['lib']

  #
  # Uses gloo 7.0's error handling (syntax_err, NotFound, warn,
  # handle_exception), 7.3's Ctrl-C handling (run_interruptible,
  # interrupted_at_prompt, Prompt#line_typed), and 7.5's running app
  # (Gloo::Core::AppObj, Prompt#read_line for timers at the prompt)
  #
  spec.add_dependency 'gloo', '>= 7.5'

  # Used by the shell runner; Ruby 4 no longer loads it by default
  # under Bundler.
  spec.add_dependency 'readline'

  #
  # Development Dependencies
  #
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  spec.add_development_dependency 'rake', '~> 13.0', '>= 13.0.1'
end
