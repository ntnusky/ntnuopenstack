# Installs the Barbican API
class ntnuopenstack::barbican::api {
  $confhaproxy = lookup('ntnuopenstack::haproxy::configure::backend', {
    'value_type'    => Boolean,
    'default_value' => true,
  })
  $rabbitservers = lookup('profile::rabbitmq::servers', {
    'value_type'    => Variant[Array[String], Boolean],
    'default_value' => false,
  })
  $queue_type = lookup('ntnuopenstack::transport::queue_type', {
    'value_type'    => Enum['ha_queues', 'quorum'],
    'default_value' => 'ha_queues',
  })
  $sync_db = lookup('ntnuopenstack::barbican::db::sync', Boolean)
  $transport_url = lookup('ntnuopenstack::transport::url')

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

  include ::apache::mod::status
  require ::ntnuopenstack::barbican::auth
  require ::ntnuopenstack::barbican::dbconnection
  include ::ntnuopenstack::barbican::firewall::api
  include ::ntnuopenstack::barbican::haproxy::backend

  class { '::barbican':
    default_transport_url => $transport_url,
    *                     => $ha_transport_conf,
  }

  class { '::barbican::api':
    enabled                      => false,
    enable_proxy_headers_parsing => $confhaproxy,
    host_href                    => '',
    service_name                 => 'httpd',
    sync_db                      => $sync_db,
  }

  class { '::barbican::wsgi::apache':
    ssl               => false,
    access_log_format => 'forwarded',
  }

  if ($queue_type == 'quorum') {
    barbican_config {
      'oslo_messaging_rabbit/kombu_reconnect_splay': value => 2;
      'oslo_concurrency/lock_path': value => '/var/lock/barbican';
    }
  }
}
