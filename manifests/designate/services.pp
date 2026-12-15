# Configures the basic requirements for designate and the designate-services
class ntnuopenstack::designate::services {
  include ::apache::mod::status
  require ::ntnuopenstack::designate::dbconnection
  include ::ntnuopenstack::designate::firewall::api

  # Common / base configuration
  $rabbitservers = lookup('profile::rabbitmq::servers', {
    'value_type'    => Variant[Array[String], Boolean],
    'default_value' => false,
  })
  $queue_type = lookup('ntnuopenstack::transport::queue_type', {
    'value_type'    => Enum['ha_queues', 'quorum'],
    'default_value' => 'ha_queues',
  })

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

  $transport_url = lookup('ntnuopenstack::transport::url')

  class { '::designate':
    default_transport_url => $transport_url,
    *                     => $ha_transport_conf,
  }

  # Coordination
  $zookeeper_servers = lookup('profile::zookeeper::servers', {
    'value_type'    => Hash[String, Stdlib::IP::Address::Nosubnet],
  })
  $zookeeper_urls = values($zookeeper_servers).map | $server | {
    "${server}:2181"
  }
  class { '::designate::coordination':
    backend_url => "'zookeeper://${join($zookeeper_urls, ',')}'",
  }
  # Until we update to >= https://review.opendev.org/c/openstack/puppet-oslo/+/917759
  ensure_packages('python3-kazoo', {
    'ensure' => 'present'
  })

  # designate-api
  $api_port = lookup('ntnuopenstack::designate::api::port')

  class { '::designate::api':
    auth_strategy    => 'keystone',
    enable_api_v2    => true,
    enable_api_admin => true,
    service_name     => 'httpd',
  }

  class { '::designate::wsgi::apache':
    access_log_format => 'forwarded',
    port              => Integer($api_port),
  }

  # designate-central
  class { 'designate::central':
    managed_resource_email     => lookup('ntnuopenstack::designate::hostmaster_email', Stdlib::Email),
    # Id of the "services" project that should own reverse zones
    managed_resource_tenant_id => lookup('ntnuopenstack::designate::project_id', String),
  }

  # designate-client
  include designate::client
  ensure_packages('bind9-utils', {
    'ensure' => 'present'
  })

  # designate-mdns
  include ::ntnuopenstack::designate::firewall::mdns
  class { 'designate::mdns':
    listen => '0.0.0.0:5354',
  }

  # designate-producer
  class { 'designate::producer':
  }

  # designate-worker
  class { 'designate::worker':
  }

  if ($queue_type == 'quorum') {
    designate_config {
      'oslo_messaging_rabbit/kombu_reconnect_splay': value => 2;
      'oslo_concurrency/lock_path': value => '/var/lock/designate';
    }
  }
}
