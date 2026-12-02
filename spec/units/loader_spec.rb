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

  it 'evaluates an RBX file before a Ruby file that comes before it and uses its class' do
    File.write(File.join(@dir, 'a_email.rb'), "class LoaderEmail < ZLoaderNode\nend\n")
    File.write(File.join(@dir, 'z_loader_node.rbx'), "class ZLoaderNode\n  KIND = 'node'\nend\n")

    dirload(@dir)

    expect(LoaderEmail::KIND).to eq('node')
  end

  it 'evaluates an RBX file before a Ruby file that uses it through another Ruby file' do
    File.write(File.join(@dir, 'a_shelf.rb'), "class LoaderRbxShelf\n  EMAIL = MLoaderRbxEmail.new\nend\n")
    File.write(File.join(@dir, 'm_loader_rbx_email.rb'), "class MLoaderRbxEmail < ZLoaderRbxNode\nend\n")
    File.write(File.join(@dir, 'z_loader_rbx_node.rbx'), "class ZLoaderRbxNode\n  KIND = 'node'\nend\n")

    dirload(@dir)

    expect(LoaderRbxShelf::EMAIL.class::KIND).to eq('node')
  end

  it 'evaluates the RBX files an RBX file uses before it and each one once' do
    File.write(File.join(@dir, 'a_page.rbx'), "class LoaderPage < MLoaderCard\nend\n")
    File.write(File.join(@dir, 'm_loader_card.rbx'), "class MLoaderCard < ZLoaderBase\n  LOADS << name\nend\n")
    File.write(File.join(@dir, 'z_loader_base.rbx'), "class ZLoaderBase\n  LOADS = []\nend\n")

    dirload(@dir)

    expect(LoaderPage::LOADS).to eq(['MLoaderCard'])
  end
end
