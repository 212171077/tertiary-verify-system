package com.tertiary.verify.security.services.impl;

import com.tertiary.verify.data_model.model.entities.User;
import com.tertiary.verify.data_model.model.repositories.UserRepository;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class UserDetailsServiceImpl implements UserDetailsService {
  @Autowired UserRepository userRepository;

  // The signed account ID is stable even if its email address changes or is reused.
  @Transactional
  public UserDetails loadUserById(Long id) throws UsernameNotFoundException {
    User user = userRepository.findByIdAndDeleted(id, false);
    if (user == null) {
      throw new UsernameNotFoundException("Account not found");
    }
    return UserDetailsImpl.build(user);
  }

  @Override
  @Transactional
  public UserDetails loadUserByUsername(String username) throws UsernameNotFoundException {
    User user = userRepository.findByEmailAndDeleted(username, false);
    if (user == null) {
      throw new UsernameNotFoundException("User Not Found with username: " + username);
    }
    return UserDetailsImpl.build(user);
  }
}
