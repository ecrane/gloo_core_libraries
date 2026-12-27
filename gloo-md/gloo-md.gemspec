
lib = File.expand_path("../lib", __FILE__)
$LOAD_PATH.unshift(lib) unless $LOAD_PATH.include?(lib)

# Read the version from the VERSION file
version = File.read(File.expand_path("lib/VERSION", __dir__)).strip

Gem::Specification.new do |spec|
  spec.name          = 'gloo-md'
  spec.version       = version
  spec.authors       = ['Eric Crane']
  spec.email         = ['eric.crane@mac.com']

  spec.summary       = %q{Gloo core library. Markdown support.}
  spec.description   = %q{Adds Markdown support to Gloo.}
  spec.homepage      = "https://github.com/ecrane/gloo"
  spec.license       = 'MIT'
  spec.required_ruby_version = '>= 3.2'

  spec.metadata["gloo.type"] = "core-library"
  spec.metadata["documentation_uri"] = "https://github.com/ecrane/gloo"

  spec.files = [
    "README.md",
    "lib/gloo-md.rb",
    "lib/md.rb",
    "lib/md_doc.rb",
    "lib/md_frontmatter.rb",
    "lib/markdown_ext.rb"
  ]

  spec.require_paths = ['lib']

  #
  # Used for markdown rendering
  #
  spec.add_dependency 'redcarpet', '~> 3.6.0'

  #
  # Uses gloo 7.6's shared converter (Gloo::Convert::DataTree) and
  # array type for frontmatter lists and nested blocks
  #
  spec.add_dependency 'gloo', '>= 7.6'

  #
  # Development Dependencies
  #
  spec.add_development_dependency 'bundler'
  spec.add_development_dependency 'minitest', '>= 5.14.2'
  spec.add_development_dependency 'rake', '~> 13.0', '>= 13.0.1'
end
