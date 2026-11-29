# A recipe is a Ruby file: a list of resources, applied top to bottom, in the order written.
# Each resource says what the machine should look like ("nginx installed"), not how to get there.
# Chef checks the current state first and only acts when something differs: that is idempotence.

# 1. Install nginx (does nothing if it is already installed).
package 'nginx'

# 2. The page: the same static file for every tool. It comes from app/index.html (copied by run.sh).
remote_file '/usr/share/nginx/html/index.html' do
  source "file://#{node['webserver']['index_source']}"
  mode '0644'
  # Reload nginx only if this file really changed. Not needed for static files, shown as an example.
  notifies :reload, 'service[nginx]', :delayed
end

# 3. config.json: the only part that changes per tool. It is built from templates/config.json.erb.
template '/usr/share/nginx/html/config.json' do
  source 'config.json.erb'
  mode '0644'
  variables(settings: node['webserver'])
end

# 4. Start nginx now and at every boot.
service 'nginx' do
  action %i[enable start]
end
