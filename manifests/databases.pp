# Defines the databases used by openstack
class ntnuopenstack::databases {
  $region = lookup('ntnuopenstack::region')
  $servicedata = lookup('ntnuopenstack::services', {
    'value_type' => Hash[String, Hash],
  })
  $fasitpw = lookup('ntnuopenstack::fasit::database::password', {
    'default_value' => undef,
    'value_type'    => Optional[String],
  })
  $zabbixpw = lookup('ntnuopenstack::zabbix::database::password', {
    'default_value' => undef,
    'value_type'    => Optional[String],
  })

  # Create databases for the openstack-services needed in the current cluster.
  # A database is created if that services database password is provided in
  # hiera, and if the service belongs in this clusters role, being region-
  # specific, common services, or all combined in single region clouds.
  $services_region = ['barbican', 'cinder', 'glance', 'heat',
    'neutron', 'nova', 'octavia', 'placement', ]
  $services_common = ['designate', 'keystone']

  $mysqlrole = lookup('profile::mysql::serverrole', {
    'default_value' => 'combined',
    'value_type'    =>  Enum['combined', 'region', 'common']
  })

  $services_default = $mysqlrole ? {
    'combined' => $services_region + $services_common,
    'region'   => $services_region,
    'common'   => $services_common,
  }

  # Allow hiera to override the role-derived databases
  $services = lookup('ntnuopenstack::service::databases', {
    'default_value' => $services_default,
    'value_type'    => Array[String],
  })

  $services.each | $service | {
    if($region in $servicedata and $service in $servicedata[$region]['services']) {
      include "::ntnuopenstack::${service}::database"
    }
  }

  $keystone = lookup('ntnuopenstack::mysql::keystone::create', {
    'default_value' => false,
    'value_type'    => Boolean,
  })
  if($keystone) {
    include ntnuopenstack::keystone::database
  }

  # If we are deploying the fasit-API, create a database-user with 
  # read-access to the databases needed. 
  if($fasitpw) {
    include ::ntnuopenstack::fasit::database
  }
  # If we are monitoring this platform with zabbix, create a user with
  # read-access to the databases for zabbix. 
  if($zabbixpw) {
    include ::ntnuopenstack::zabbix::database
  }
}
