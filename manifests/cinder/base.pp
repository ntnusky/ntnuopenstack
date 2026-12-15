# Configures the base cinder config
class ntnuopenstack::cinder::base {
  # Credentials for the messagequeue
  $transport_url = lookup('ntnuopenstack::transport::url', String)
  $rabbitservers = lookup('profile::rabbitmq::servers', {
    'value_type'    => Variant[Boolean, Array[String]],
    'default_value' => false,
  })
  $queue_type = lookup('ntnuopenstack::transport::queue_type', {
    'value_type'    => Enum['ha_queues', 'quorum'],
    'default_value' => 'ha_queues',
  })

  # Get the internal url to the glance API:
  $services = lookup('ntnuopenstack::services', {
    'value_type' => Hash[String, Hash[String, Variant[Hash, String]]],
  })
  $region_name = lookup('ntnuopenstack::region')
  $api_internal = $services[$region_name]['url']['internal']

  $auth_url = lookup('ntnuopenstack::keystone::auth::url')

  if ($rabbitservers) {
    if ($queue_type == 'quorum') {
      $ha_transport_conf = {
        rabbit_qos_prefetch_count     => 1,
        rabbit_quorum_queue           => true,
        rabbit_stream_fanout          => true,
        rabbit_transient_queues_ttl   => 0,
        rabbit_transient_quorum_queue => true,
        rabbit_use_queue_manager      => true,
      }
    } elsif ($queue_type == 'ha_queues') {
      $ha_transport_conf = {
        rabbit_ha_queues    => true,
        amqp_durable_queues => true,
      }
    }
  } else {
    $ha_transport_conf = {}
  }

  require ::ntnuopenstack::cinder::auth
  include ::ntnuopenstack::cinder::dbconnection
  require ::ntnuopenstack::cinder::sudo
  require ::ntnuopenstack::repo

  class { '::cinder':
    default_transport_url => $transport_url,
    *                     => $ha_transport_conf,
  }

  class { '::cinder::glance':
    auth_type          => 'password',
    auth_url           => $auth_url,
    glance_api_servers => "${api_internal}:9292",
    password           =>
      $services[$region_name]['services']['glance']['keystone']['password'],
    region_name        => $region_name,
    username           =>
      $services[$region_name]['services']['glance']['keystone']['username'],
  }

  class { '::cinder::nova':
    auth_type   => 'password',
    auth_url    => $auth_url,
    interface   => 'internal',
    password    =>
      $services[$region_name]['services']['nova']['keystone']['password'],
    region_name => $region_name,
    username    =>
      $services[$region_name]['services']['nova']['keystone']['username'],
  }

  if ($queue_type == 'quorum') {
    cinder_config { 'oslo_messaging_rabbit/kombu_reconnect_splay':
      value => 2,
    }
  }
}
