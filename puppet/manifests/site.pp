# Entry point for `puppet apply`. run.sh passes the values from hosts/<env>.env
# as FACTER_* environment variables, which Puppet sees as facts ($facts['lab_env']).
# Here we hand those facts to the webserver class as parameters.
node default {
  class { 'webserver':
    env           => $facts['lab_env'],
    fqdn          => $facts['lab_fqdn'],
    instance_id   => $facts['lab_instance_id'],
    instance_type => $facts['lab_instance_type'],
    region        => $facts['lab_region'],
    accent        => $facts['lab_accent'],
    deployed_at   => $facts['lab_deployed_at'],
  }
}
