# Performs common base-configuration of nova.
class ntnuopenstack::nova::common::base (
  Hash    $extra_options = {},
){
  include ::ntnuopenstack::nova::common::glance
  include ::ntnuopenstack::nova::common::placement
  include ::ntnuopenstack::nova::common::sudo

  # RabbitMQ connection-information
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

  class { '::nova':
    default_transport_url => $transport_url,
    *                     => $ha_transport_conf + $extra_options,
  }

  if ($queue_type == 'quorum') {
    nova_config { 'oslo_messaging_rabbit/kombu_reconnect_splay':
      value => 2,
    }
  }
}
