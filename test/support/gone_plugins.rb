# As if plugins were not installed any more, their profiles included
module GonePlugins
  # @param gems [Array<String>] parts of the names of the plugins that are gone
  def without(*gems)
    path = HTM.config.domain.path
    left = Htmseek::Registry.new
    left.plugins.concat(Htmseek.registry.plugins.reject { |plugin| gems.any? { plugin.gem.include?(it) } })
    Dir.mktmpdir do |root|
      HTM.config.domain.path = Htmseek::DomainFolder.build(left.domains, into: root).to_s
      Htmseek.stub(:registry, left) { yield }
    ensure
      HTM.config.domain.path = path
    end
  end
end
