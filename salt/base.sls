# SaltStack masterless state mirroring the Ansible `base` role (R2).
# Apply locally with: salt-call --local state.apply base

hpc_group:
  group.present:
    - name: hpc

hpc_user:
  user.present:
    - name: hpcuser
    - gid: hpc
    - shell: /bin/bash
    - home: /home/hpcuser
    - createhome: true
    - require:
      - group: hpc_group

/shared:
  file.directory:
    - user: hpcuser
    - group: hpc
    - mode: "2775"
    - makedirs: true
    - require:
      - user: hpc_user

base_packages:
  pkg.installed:
    - pkgs:
      - chrony
      - openssh-server
      - openssh-clients
      - git
      - curl
      - gcc
      - make
      - python3

chronyd:
  service.running:
    - enable: true
    - require:
      - pkg: base_packages
