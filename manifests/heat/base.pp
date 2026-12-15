# Perfomes basic heat configuration
class ntnuopenstack::heat::base {
  # Openstack settings
  $region = lookup('ntnuopenstack::region', String)
  $keystone_admin  = lookup('ntnuopenstack::keystone::endpoint::admin', Stdlib::Httpurl)
  $keystone_internal = lookup('ntnuopenstack::keystone::endpoint::internal', Stdlib::Httpurl)

  # Rabbitmq servers
  $transport_url = lookup('ntnuopenstack::transport::url', String)
  $rabbitservers = lookup('profile::rabbitmq::servers', {
    'value_type'    => Variant[Boolean, Array[String]],
    'default_value' => false,
  })
  $queue_type = lookup('ntnuopenstack::transport::queue_type', {
    'value_type'    => Enum['ha_queues', 'quorum'],
    'default_value' => 'ha_queues',
  })

  include ::ntnuopenstack::heat::auth
  include ::ntnuopenstack::heat::cache
  require ::ntnuopenstack::heat::dbconnection
  require ::ntnuopenstack::repo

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

  class { '::heat':
    default_transport_url        => $transport_url,
    region_name                  => $region,
    enable_proxy_headers_parsing => true,
    *                            => $ha_transport_conf,
  }

  class { '::ntnuopenstack::heat::domain':
    create_domain => false,
  }

  if ($queue_type == 'quorum') {
    heat_config {
      'oslo_messaging_rabbit/kombu_reconnect_splay': value => 2;
      'oslo_concurrency/lock_path': value => '/var/lock/heat';
    }
  }
}
