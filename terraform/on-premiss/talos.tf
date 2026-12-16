variable "talos_macs" {
  type        = map(string)
  default     = {}
  description = "Existing MAC addresses to preserve when adopting production Talos VMs."
}

locals {
  talos_nodes = {
    control  = { vmid = 1005, node = "pve02", cores = 4, memory = 6144, storage = "vm", install_octet = 60 }
    worker01 = { vmid = 1006, node = "pve01", cores = 4, memory = 8192, storage = "vm", install_octet = 61 }
    worker02 = { vmid = 1007, node = "pve02", cores = 16, memory = 32768, storage = "local-lvm", install_octet = 62 }
    worker03 = { vmid = 1008, node = "pve03", cores = 6, memory = 24576, storage = "local-lvm", install_octet = 63 }
  }
}

resource "proxmox_vm_qemu" "talos" {
  for_each                  = local.talos_nodes
  name                      = "talos-${each.key}"
  vmid                      = each.value.vmid
  target_node               = each.value.node
  power_state               = "running"
  start_at_node_boot        = true
  automatic_reboot          = false
  automatic_reboot_severity = "warning"
  memory                    = each.value.memory
  balloon                   = 0
  bios                      = "ovmf"
  machine                   = "q35"
  scsihw                    = "virtio-scsi-pci"
  boot                      = "order=scsi0"
  agent                     = 1
  define_connection_info    = false

  startup_shutdown {
    order            = -1
    shutdown_timeout = -1
    startup_delay    = -1
  }

  cpu {
    type    = "host"
    cores   = each.value.cores
    sockets = 1
  }
  efidisk {
    storage           = each.value.storage
    efitype           = "4m"
    pre_enrolled_keys = false
  }
  network {
    id        = 0
    model     = "virtio"
    bridge    = "service"
    macaddr   = lookup(var.talos_macs, each.key, null)
    link_down = false
  }
  network {
    id        = 1
    model     = "virtio"
    bridge    = "ceph"
    link_down = false
  }
  disks {
    scsi {
      scsi0 {
        disk {
          storage    = each.value.storage
          size       = "32G"
          emulatessd = true
          discard    = true
        }
      }
    }
    ide {
      ide2 {
        cdrom {
          iso = "cephfs:iso/talos-v1.14.6-install-${each.value.install_octet}.iso"
        }
      }
    }
  }
}
