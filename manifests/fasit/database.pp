# Configures a database-user for the fasit-API
class ntnuopenstack::fasit::database {
  $username = lookup('ntnuopenstack::fasit::database::username', {
    'default_value' => 'fasit',
    'value_type'    => String,
  })
  $password = lookup('ntnuopenstack::fasit::database::password', {
    'value_type'    => String,
  })

  $databases = [
    'keystone',
    'neutron',
  ]

  mysql_user { "${username}@%":
    ensure        => 'present',
    password_hash => mysql::password($password),
  }

  $databases.each | $database | {
    mysql_grant { "${username}@%/${database}.*":
      ensure     => 'present',
      options    => ['GRANT'],
      privileges => ['SELECT'],
      table      => "${database}.*",
      user       => "${username}@%",
      require    => Mysql_user["${username}@%"],
    }
  }
}
