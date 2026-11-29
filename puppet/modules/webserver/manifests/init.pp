# webserver: nginx serving the lab page plus a config.json written from a template.
#
# Puppet is declarative: each block below says what should be true, not how to
# get there. Order in this file does not matter; only the require/notify
# relationships do.
class webserver (
  String $env,
  String $fqdn,
  String $instance_id,
  String $instance_type,
  String $region,
  String $accent,
  String $deployed_at,
  # Where run.sh copied app/index.html on the instance.
  String $index_source = '/tmp/puppet-lab/index.html',
) {
  $docroot = '/usr/share/nginx/html'

  # 1. The package. Does nothing if nginx is already installed.
  package { 'nginx':
    ensure => installed,
  }

  # 2. The static page, the same for every tool.
  file { "${docroot}/index.html":
    ensure  => file,
    source  => $index_source,
    mode    => '0644',
    require => Package['nginx'],  # the directory comes from the package
  }

  # 3. config.json, the only part that changes per tool, built from an EPP template.
  file { "${docroot}/config.json":
    ensure  => file,
    content => epp('webserver/config.json.epp', {
      env           => $env,
      fqdn          => $fqdn,
      instance_id   => $instance_id,
      instance_type => $instance_type,
      region        => $region,
      accent        => $accent,
      deployed_at   => $deployed_at,
    }),
    mode    => '0644',
    require => Package['nginx'],
  }

  # 4. Running and enabled at boot. Needs the package first. nginx reads these
  # static files on every request, so no restart (notify) is needed when they
  # change.
  service { 'nginx':
    ensure  => running,
    enable  => true,
    require => Package['nginx'],
  }
}
