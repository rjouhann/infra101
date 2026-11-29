# Attributes are the cookbook's settings. These are only defaults: run.sh overrides them with the
# values Terraform wrote to hosts/<env>.env (through the node JSON file).
default['webserver']['env']           = 'staging'
default['webserver']['fqdn']          = 'localhost'
default['webserver']['instance_id']   = 'unknown'
default['webserver']['instance_type'] = 'unknown'
default['webserver']['region']        = 'unknown'
default['webserver']['accent']        = '#F2A93B'  # try another colour (see README)
default['webserver']['tool']          = 'chef'
default['webserver']['deployed_at']   = 'unknown'

# run.sh copies app/index.html here before Chef runs.
default['webserver']['index_source']  = '/tmp/chef-lab/index.html'
