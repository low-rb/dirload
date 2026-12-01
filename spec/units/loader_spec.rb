# frozen_string_literal: true

require 'tmpdir'
require_relative '../../lib/dirload'

RSpec.describe Dirload::Loader do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
      Dirload.unload(dir)
    end
  end

  it 'autoloads a constant a file uses while it loads from a file that comes after it' do
    File.write(File.join(@dir, 'a_shelf.rb'), "class LoaderShelf\n  FIRST = ZLoaderTag.new(name: 'rye')\nend\n")
    File.write(File.join(@dir, 'z_loader_tag.rb'), "ZLoaderTag = Data.define(:name)\n")

    dirload(@dir)

    expect(LoaderShelf::FIRST.name).to eq('rye')
  end

  it 'looks a constant up in the namespace it was used in before the ones around it' do
    File.write(File.join(@dir, 'a_shelf.rb'), "module LoaderShelves\n  class Shelf\n    KIND = Kind::NAME\n  end\nend\n")
    File.write(File.join(@dir, 'm_kind.rb'), "module LoaderShelves\n  module Kind\n    NAME = 'shelf'\n  end\nend\n")
    File.write(File.join(@dir, 'z_kind.rb'), "module Kind\n  NAME = 'top level'\nend\n")

    dirload(@dir)

    expect(LoaderShelves::Shelf::KIND).to eq('shelf')
  end
end
