removed {
  from = module.k8s

  lifecycle {
    destroy = false
  }
}

removed {
  from = proxmox_vm_qemu.k8s_master_ha

  lifecycle {
    destroy = false
  }
}
